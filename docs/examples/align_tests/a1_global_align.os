let PAGE: u8[4096] align(4096);

function touch() => int {
    PAGE[0] = 7;
    return PAGE[0] as int;
}

let r: int = touch();
