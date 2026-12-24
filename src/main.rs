use std::io;

fn half(even: u8) -> u8 {
    even / 2
}

fn main() {
    let mut input = String::new();
    io::stdin().read_line(&mut input).unwrap();
    let n: u8 = input.trim().parse().unwrap();
    println!("half({}) = {}", n, half(n));
}