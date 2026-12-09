// How ssh gets a password when the lab logs in with one. ssh cannot be handed a password; it can
// only be told to run a program that prints it (SSH_ASKPASS). That program is node itself, started
// by ssh with the prompt as its only argument, and this file is loaded first through NODE_OPTIONS.
// No shell or .cmd file is involved, so the prompt text (which the server chooses) is never parsed
// by anything. The password comes from the environment that the dev server gave the ssh process.
if (process.env.LAB_ASKPASS === '1') {
  const prompt = process.argv[1] ?? '';
  // ssh also asks here whether to trust a new host key. That is never answered with the password.
  if (/\(yes\/no/i.test(prompt)) process.exit(1);
  process.stdout.write((process.env.LAB_SSH_PASSWORD ?? '') + '\n');
  process.exit(0);
}
