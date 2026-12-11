// [emu] examples/programs/gb/emu/emu_thread.os: emulation thread. Included by emu.os (textual paste, order matters).
function emuThread(arg: void*) => u32 {
    let c: EmuCtx* = arg as EmuCtx*;
    let last: u64 = Time.monotonicNs();
    let acc: double = 0.0;
    let rtcAcc: double = 0.0;
    let saveAcc: double = 0.0;
    let autoAcc: double = 0.0;
    let frameS: double = 0.0167427;          // same frame time on both machines
    let psNs: u64 = 0;
    let psN: int = 0;
    let psMaxNs: u64 = 0;                    // debug: slowest PS1 frame / longest loop gap in the last second
    let dtMaxMs: int = 0;
    while (c.quit.load() == 0) {
        let now: u64 = Time.monotonicNs();
        let dt: double = ((now - last) as double) / 1000000000.0;
        last = now;
        let dms: int = (dt * 1000.0) as int;
        if (dms > dtMaxMs) { dtMaxMs = dms; }
        if (LOG_EMU && dt > 0.12 && c.log.load() != 0 && c.run.load() != 0) {
            Console.print("emu: thread starved by the OS for ");
            Console.print((dt * 1000.0) as int);
            Console.println(" ms");
        }
        if (dt > 0.25) {
            sndFlush(c);                     // this thread was starved: drop the queued sound and the frame backlog
            acc = 0.0;
        }
        if (dt > 0.1) { dt = 0.1; }
        let kind: int = (c.kind.load()) as int;
        if (c.run.load() == 0 || kind == 0) {
            acc = 0.0;
            saveAcc = 0.0;
            autoAcc = 0.0;
            rtcAcc = 0.0;
            Thr.sleepMs(5);
        } else {
            let paused: bool = c.paused.load() != 0;
            let fast: bool = c.fast.load() != 0;
            let mute: bool = c.mute.load() != 0;
            let todo: int = 0;
            if (paused) {
                acc = 0.0;
            } else if (fast) {
                todo = 6;
                if (kind == 3) { todo = 4; }       // PS1 frames are about 7 ms: 4 per tick is roughly 3x speed
                if (kind == 4) { todo = 2; }       // N64 frames are much slower
                acc = 0.0;
            } else {
                acc = acc + dt;
                if (acc > 0.1) { acc = 0.1; }
                // PS1: the SPU makes 735 frames per emulated frame, so one frame must last 735 / 44100 s (the shared 0.0167427 s
                // delivered only 43897 of the 44100 frames/s). GB/GBA/GBC keep their own nominal frame time.
                // All cores: the clock follows the sound queue level (target 2560 frames), so the audio device clock, the OS timer
                // and thread jitter can never drain or overfill the queue. Speed changes by 3% at most; pitch is unchanged.
                let frameEff: double = frameS;
                if (kind == 3 || kind == 4) { frameEff = 0.0166667; }
                if (c.sndOk && !mute && SND_STATE == 0x1012) {
                    let err: double = ((SND_LEVEL - 4096) as double) / 4096.0;
                    if (err > 1.0) { err = 1.0; }
                    if (err < -1.0) { err = -1.0; }
                    frameEff = frameEff * (1.0 + 0.03 * err);
                }
                while (acc >= frameEff && todo < 4) {
                    acc = acc - frameEff;
                    todo = todo + 1;
                }
            }
            // sound queue nearly dry: run a frame now instead of waiting for the clock (the core is faster than real time)
            if (kind == 3 && todo == 0 && !paused && !fast && c.sndOk && !mute && SND_LEVEL < 2048) { todo = 1; }
            // N64: game frames cost very different amounts (about every 3rd one rasterizes), so run ahead whenever the sound queue is below its target
            if (kind == 4 && todo == 0 && !paused && !fast && c.sndOk && !mute && SND_LEVEL < 4096) { todo = 1; }
            if ((kind == 3 || kind == 4) && todo > 1 && !fast) { todo = 1; }     // never pile up slow PS1 frames while holding the lock
            let t0: u64 = Time.monotonicNs();
            c.em.lock();
            let t1: u64 = Time.monotonicNs();
            if (c.run.load() != 0 && ((c.kind.load()) as int) == kind) {
                // buttons
                let nkeys: int = 8;
                if (kind == 2) { nkeys = 10; }
                if (kind == 3 || kind == 4) { nkeys = 16; }
                let keys: int = (c.keys.load()) as int;
                let ap: int = (c.applied.load()) as int;
                if (keys != ap) {
                    for (let i: int = 0; i < nkeys; i = i + 1) {
                        let m: int = 1 << i;
                        if ((keys & m) != (ap & m)) {
                            if (kind == 4) {
                                N64.n64SetButton(i, (keys & m) != 0);
                            } else if (kind == 3) {
                                PS1.ps1SetButton(i, (keys & m) != 0);
                            } else if (kind == 2) {
                                c.adv.setKey(i, (keys & m) != 0);
                            } else {
                                c.gb.setKey(i, (keys & m) != 0);
                            }
                        }
                    }
                    if (kind == 4) {                                  // analog stick from bits 16-19 (opposite directions cancel)
                        let sx: int = 0;
                        let sy: int = 0;
                        if ((keys & 65536) != 0) { sx = sx + 80; }
                        if ((keys & 131072) != 0) { sx = sx - 80; }
                        if ((keys & 262144) != 0) { sy = sy + 80; }
                        if ((keys & 524288) != 0) { sy = sy - 80; }
                        N64.n64SetStick(sx, sy);
                    }
                    c.applied.store(keys as i64);
                }
                // frames
                let ffN: int = 0;
                for (let k: int = 0; k < todo; k = k + 1) {
                    if (kind == 4) {
                        N64.n64SetSkipGfx(c.sndOk && !mute && !fast && SND_LEVEL < 1200);   // emergency only: skip drawing when the sound queue is nearly empty (a higher limit caused video jitter)
                        let q0: u64 = Time.monotonicNs();
                        N64.n64Frame();
                        c.fm.lock();
                        n64Grab();
                        c.fm.unlock();
                        psNs = psNs + (Time.monotonicNs() - q0);
                        psN = psN + 1;
                        if (psN >= 60) {
                            if (LOG_EMU && c.log.load() != 0) {
                                Console.print("n64: average ms per frame "); Console.print((psNs / 60000000) as int);
                                Console.print("  (needs <= 16 for full speed)  audio queue level="); Console.println(SND_LEVEL);
                            }
                            psNs = 0;
                            psN = 0;
                        }
                    } else if (kind == 3) {
                        let p0: u64 = Time.monotonicNs();
                        PS1.ps1Frame();
                        let fns: u64 = Time.monotonicNs() - p0;
                        psNs = psNs + fns;
                        if (fns > psMaxNs) { psMaxNs = fns; }
                        psN = psN + 1;
                        c.fm.lock();
                        psGrab();
                        c.fm.unlock();
                        if (psN >= 60) {
                            if (LOG_EMU && c.log.load() != 0) {
                                Console.print("SNDDBG pushes="); Console.print(SND_PUSHES);
                                Console.print(" offered="); Console.print(SND_OFFERED);
                                Console.print(" accepted="); Console.print(SND_ACCEPTED);
                                Console.print(" emptyQueue="); Console.print(SND_EMPTY);
                                Console.print(" flushes="); Console.print(SND_FLUSHES);
                                Console.print(" alState="); Console.print(SND_STATE);
                                Console.print(" level="); Console.print(SND_LEVEL);
                                Console.print(" plays="); Console.print(SND_PLAYS);
                                Console.print(" alErrN="); Console.print(SND_ERRN);
                                Console.print(" alErr="); Console.print(SND_ERR);
                                Console.print(" errSite="); Console.print(SND_ESITE);
                                Console.print(" uqErr="); Console.print(SND_EUQ);
                                Console.print(" bufErr="); Console.print(SND_EBUF);
                                Console.print(" qErr="); Console.print(SND_EQ);
                                Console.print(" playErr="); Console.print(SND_EPL);
                                Console.print(" direct="); Console.print(SND_ERRD);
                                Console.print(" spat="); Console.print(SND_ERRS);
                                Console.print(" sndOk="); if (c.sndOk) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" mute="); if (mute) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" fast="); if (fast) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" paused="); if (paused) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" spuN="); Console.print(PS1.spuAudioCount());
                                Console.print("\n");
                                Console.print("TIMEDBG maxFrameMs="); Console.print((psMaxNs / 1000000) as int);
                                Console.print(" maxLoopMs="); Console.print(dtMaxMs);
                                Console.print("\n");
                                Console.print("ps1: average ms per frame ");
                                Console.print((psNs / 60000000) as int);
                                Console.print("   PC = ");
                                PS1.ps1PrintPC();
                            }
                            psNs = 0;
                            psN = 0;
                            psMaxNs = 0;
                            dtMaxMs = 0;
                        }
                    } else if (kind == 2) {
                        c.adv.runFrame(280896);          // 228 lines of 1232 clocks
                    } else {
                        c.gb.runFrame(70224);
                    }
                    if (fast && kind != 3 && kind != 4) {
                        // fast-forward: keep every 6th sample so the sound plays sped up instead of being dropped
                        if (kind == 2) {
                            ffN = decimate(c.adv.audioPtr(), c.adv.audioCount(), 6, ffN);
                            c.adv.audioClear();
                        } else {
                            ffN = decimate(c.gb.audioPtr(), c.gb.audioCount(), 6, ffN);
                            c.gb.audioClear();
                        }
                    }
                }
                if (fast && ffN > 0 && c.sndOk && !mute) { sndPush(c, FFB, ffN); }
                let play: bool = c.sndOk && !mute && !paused && !fast;
                if (kind == 4) {
                    ffN = 0;
                    let n4: int = N64.n64AudioCount();
                    if (n4 > 0) {
                        if (play) { sndPush(c, N64.n64AudioPtr(), n4); }
                        N64.n64AudioClear();                          // always clear, or AI_OUT fills up while muted / paused / fast
                    }
                } else if (kind == 3) {
                    let np: int = PS1.spuAudioCount();
                    if (np > 0) {
                        if (WAV_CAP) { wavCapture(PS1.spuAudioPtr(), np); }
                        if (TONE_TEST) {
                            let tn: int = toneFill(np);
                            if (play) { sndPush(c, TONEBUF, tn); }
                        } else if (fast) {
                            // fast-forward: every 4th stereo frame of the (up to 4) frames run this tick, played sped up
                            if (c.sndOk && !mute && !paused) {
                                let fn: int = decimate(PS1.spuAudioPtr(), np, 4, 0);
                                if (fn > 0) { sndPush(c, FFB, fn); }
                            }
                        } else {
                            if (play) { sndPush(c, PS1.spuAudioPtr(), np); }
                        }
                        PS1.spuAudioClear();
                    }
                } else if (kind == 2) {
                    let ga: int = c.adv.audioCount();
                    if (ga > 0) {
                        if (play) { sndPush(c, c.adv.audioPtr(), ga); }
                        c.adv.audioClear();
                    }
                } else {
                    let na: int = c.gb.audioCount();
                    if (na > 0) {
                        if (play) { sndPush(c, c.gb.audioPtr(), na); }
                        c.gb.audioClear();
                    }
                    rtcAcc = rtcAcc + dt;
                    if (rtcAcc >= 1.0) {
                        let secs: int = rtcAcc as int;
                        c.gb.rtcAdvance(secs);
                        rtcAcc = rtcAcc - (secs as double);
                    }
                }
                // battery save every second when cart RAM changed; Auto state every 20 s
                saveAcc = saveAcc + dt;
                if (saveAcc >= 1.0) {
                    saveAcc = 0.0;
                    if (flushSave(c.gb, c.adv, kind, c.sp, false)) { c.toast.store(1); }
                }
                autoAcc = autoAcc + dt;
                if (autoAcc >= 20.0) {
                    autoAcc = 0.0;
                    if (G_RESUME != 0 && !paused) {
                        if (kind == 3) { ps1AutoState(((c.slot.load()) as int), c.gb, c.adv); }
                        else { saveStateFile(((c.slot.load()) as int), 0, kind, c.gb, c.adv); }
                    }
                }
            }
            c.em.unlock();
            let t2: u64 = Time.monotonicNs();
            if (LOG_EMU && c.log.load() != 0) {
                let waitMs: int = ((t1 - t0) / 1000000) as int;
                let workMs: int = ((t2 - t1) / 1000000) as int;
                if (waitMs > 20) { Console.print("emu: waited "); Console.print(waitMs); Console.println(" ms for the core lock (window thread held it)"); }
                if (workMs > 30) { Console.print("emu: frames + saves took "); Console.print(workMs); Console.print(" ms, frames run "); Console.println(todo); }
            }
            Thr.sleepMs(1);                  // lets the window thread take the lock; also paces the loop
        }
    }
    return 0;
}
