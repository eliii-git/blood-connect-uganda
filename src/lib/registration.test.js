import { describe, expect, test } from "bun:test";
import { assertAccountComplete, shouldRedirectFromAuth } from "./registration";

describe("registration completion safeguards", () => {
  test("a signup session cannot trigger early dashboard navigation", () => {
    expect(shouldRedirectFromAuth("signup", false, true)).toBe(false);
  });
  test("an authenticated sign-in still redirects", () => {
    expect(shouldRedirectFromAuth("signin", false, true)).toBe(true);
    expect(shouldRedirectFromAuth("signin", true, true)).toBe(false);
    expect(shouldRedirectFromAuth("signin", false, false)).toBe(false);
  });
  test("a role without its donor or facility record cannot report completion", () => {
    expect(() => assertAccountComplete(true, false)).toThrow("account setup is incomplete");
  });
  test("a role without its profile cannot report completion", () => {
    expect(() => assertAccountComplete(false, true)).toThrow("account setup is incomplete");
  });
  test("a complete account can continue without modifying its records", () => {
    expect(() => assertAccountComplete(true, true)).not.toThrow();
  });
});
