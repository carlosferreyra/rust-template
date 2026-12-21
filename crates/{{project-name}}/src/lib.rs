//! Public library for `{{project-name}}`.
//!
//! # Examples
//!
//! Documentation tests exercise the public API as a downstream caller.
//! ```
//! assert_eq!({{crate_name}}::hello(), "Hello from {{project-name}}!");
//! todo!("TEST_OBLIGATION: replace this documentation example with domain assertions");
//! ```

/// Returns a starter message.
#[must_use]
pub const fn hello() -> &'static str {
    "Hello from {{project-name}}!"
}

#[cfg(test)]
mod tests {
    // Unit tests can access private items through `super`.
    #[test]
    fn unit_behavior() {
        assert_eq!(super::hello(), "Hello from {{project-name}}!");
        todo!("TEST_OBLIGATION: replace this unit example with domain assertions");
    }
}
