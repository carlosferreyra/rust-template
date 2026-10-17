//! Integration tests access only the crate's public API.

#[test]
fn integration_behavior() {
    assert_eq!({{crate_name}}::hello(), "Hello from {{project-name}}!");
    todo!("TEST_OBLIGATION: replace this integration example with domain assertions");
}
