// standard/1/Permissions.os: asking the system for access. Desktop systems have nothing to ask, so everything is
// already granted. Android has its own file (platform/android/Permissions.os).
//   module Perm = import "standard/1/Permissions.os";
//   if (!Perm.hasStorage()) Perm.requestStorage();     // then poll hasStorage(): the answer comes later
function has(name: char*) => bool { return true; }
function request(name: char*) => void { }
function hasStorage() => bool { return true; }
function requestStorage() => void { }
