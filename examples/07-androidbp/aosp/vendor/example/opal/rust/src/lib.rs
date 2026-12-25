//! lib.rs - colors for the command opalctl

/// Parse a color written RRGGBB in hexadecimal, with an optional "#".
pub fn parse(text: &str) -> Option<i32> {
    let digits = text.strip_prefix('#').unwrap_or(text);
    if digits.len() != 6 {
        return None;
    }
    i32::from_str_radix(digits, 16).ok()
}

#[cfg(test)]
mod tests {
    use super::parse;

    /// Accept six digits only.
    #[test]
    fn parses_six_digits() {
        assert_eq!(Some(0x10ff00), parse("#10ff00"));
        assert_eq!(None, parse("10ff"));
        assert_eq!(None, parse("10ffzz"));
    }
}
