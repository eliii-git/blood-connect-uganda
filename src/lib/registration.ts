/** A sign-up session can arrive before the application records are created. */
export function shouldRedirectFromAuth(mode: string, loading: boolean, hasUser: boolean) {
  return mode !== "signup" && !loading && hasUser;
}

/** Existing roles alone do not prove that onboarding finished successfully. */
export function assertAccountComplete(profileExists: boolean, roleRecordExists: boolean) {
  if (!profileExists || !roleRecordExists) {
    throw new Error(
      "Your account setup is incomplete. Please contact your platform administrator before continuing.",
    );
  }
}
