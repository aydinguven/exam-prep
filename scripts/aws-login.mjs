// Signing in to AWS from the app. The app starts the AWS CLI's own sign-in and shows what it
// prints; the CLI opens the AWS sign-in page in the browser of this PC and stores the temporary
// credentials in its own cache. No password, key or token passes through the app.
//
//   a profile of IAM Identity Center (sso_session or sso_start_url)  ->  aws sso login --profile P
//   any other profile, also one that does not exist yet              ->  aws login --profile P --region R
//
// `aws login` (sign-in with the credentials of the AWS console) needs AWS CLI 2.32.0 or newer.
import { PROFILE_RE, REGION_RE, explainCliError, makeAwsExec } from './aws-lab.mjs';

/** The first version of the AWS CLI that has `aws login`. */
export const LOGIN_MIN_VERSION = [2, 32, 0];
/** How long the user has to finish in the browser. */
const SIGN_IN_TIMEOUT_MS = 10 * 60_000;

/** [major, minor, patch] from the output of `aws --version`, or null. */
export function cliVersion(text) {
  const m = /aws-cli\/(\d+)\.(\d+)\.(\d+)/.exec(String(text));
  return m ? [Number(m[1]), Number(m[2]), Number(m[3])] : null;
}

const olderThan = (v, min) => {
  for (let i = 0; i < 3; i++) if (v[i] !== min[i]) return v[i] < min[i];
  return false;
};

/**
 * Signs the profile in and then asks AWS who it is. Prints what happens through onChunk and
 * returns { ok, exitCode, stdout, stderr }. The sign-in counts only when the identity call
 * works afterwards, whatever the CLI's exit code was.
 *
 * replace: the user chose in the app to replace the sign-in of a profile that is signed in as
 * somebody else, so the CLI's question about that is answered with yes. Without it nobody
 * answers, the CLI changes nothing, and the result says how to go on.
 */
const OVERWRITE_RE = /already configured to use/i;
export async function runAwsLogin({ profile: rawProfile, region: rawRegion, replace = false }, onChunk = () => {}, { exec, signal } = {}) {
  let stdout = '';
  let stderr = '';
  const out = (text) => {
    stdout += text;
    onChunk('stdout', text);
  };
  const fail = (text, exitCode = 1) => {
    stderr += `${text}\n`;
    onChunk('stderr', `${text}\n`);
    return { ok: false, exitCode, stdout, stderr };
  };
  const profile = String(rawProfile ?? '').trim();
  const region = String(rawRegion ?? '').trim();
  // A sign-in without a profile name would rewrite [default], which every AWS tool on the PC uses.
  if (!profile || !PROFILE_RE.test(profile)) return fail('Enter a profile name first, for example examprep. The sign-in is stored under that name.');
  if (!REGION_RE.test(region)) return fail('A Region looks like us-east-1 or eu-central-1.');
  const run = exec ?? makeAwsExec({ signal });
  const quiet = (args) => run(args, { timeoutMs: 20_000 });
  // The CLI's own words reach the page as they come: the fallback URL must be readable while it waits.
  const shown = (args, more = {}) => run(args, { timeoutMs: SIGN_IN_TIMEOUT_MS, onChunk: (_stream, text) => out(text), ...more });

  out(`Looking at profile ${profile} in your AWS CLI ...\n`);
  const versionRes = await quiet(['--version']);
  if (versionRes.code !== 0) return fail(versionRes.stderr.trim() || 'The AWS CLI did not run.', 127);
  const version = cliVersion(versionRes.stdout || versionRes.stderr);

  const setting = async (key) => {
    const res = await quiet(['configure', 'get', key, '--profile', profile]);
    return res.code === 0 && res.stdout.trim() !== '';
  };
  const sso = (await setting('sso_session')) || (await setting('sso_start_url'));

  let cli;
  if (sso) {
    out(`Profile ${profile} uses IAM Identity Center. Starting: aws sso login --profile ${profile}\n`);
    out('Your browser opens the sign-in page of your access portal. Finish there, then come back.\n\n');
    cli = await shown(['sso', 'login', '--profile', profile]);
  } else {
    // `aws login` only runs on a profile that is new, empty, or was made by `aws login` before.
    // A profile with access keys, a role or a credential process is left as it is.
    // `aws configure list` shows keys masked, so the app still never reads one.
    if (!(await setting('login_session'))) {
      const listed = await quiet(['configure', 'list', '--profile', profile]);
      const row = /^\s*access_key\b.*$/m.exec(listed.stdout)?.[0];
      if (listed.code === 0 && row && !/<not set>/.test(row)) {
        return fail(
          `Profile ${profile} already has credentials of its own (access keys, a role or a credential process), which need no sign-in here: press "Check who this profile is". To sign in with the browser instead, type another profile name.`,
        );
      }
    }
    if (version && olderThan(version, LOGIN_MIN_VERSION)) {
      return fail(
        `Signing in from the app needs AWS CLI ${LOGIN_MIN_VERSION.join('.')} or newer, and this PC has ${version.join('.')}. Update the AWS CLI (Windows: winget upgrade Amazon.AWSCLI) and start the app again.`,
      );
    }
    out(`Starting: aws login --profile ${profile} --region ${region}\n`);
    out('Your browser opens the AWS sign-in page. Sign in to your lab account there, then come back.\n\n');
    cli = await shown(['login', '--profile', profile, '--region', region], replace ? { answer: { when: /\(y\/n\):\s*$/, text: 'y\n' } } : {});
  }
  if (signal?.aborted || cli.code === 130) return fail('Stopped. Nothing was signed in.', 130);
  const said = `${cli.stdout}\n${cli.stderr}`;
  // Asked before the identity call: the old sign-in may still work, and that is not this sign-in.
  if (OVERWRITE_RE.test(said) && !replace) {
    return fail(
      `\nProfile ${profile} is already signed in as somebody else, and the AWS CLI asks before it replaces that sign-in. Nothing was changed. Press "Replace the sign-in" below, or type another profile name.`,
    );
  }

  const me = await quiet(['sts', 'get-caller-identity', '--output', 'json', '--region', region, '--profile', profile]);
  if (me.code === 0) {
    let id = {};
    try {
      id = JSON.parse(me.stdout);
    } catch {
      // The identity check on the page says more.
    }
    out(`\nSigned in: profile ${profile} reaches account ${id.Account ?? '?'} as ${id.Arn ?? '?'}.\n`);
    return { ok: true, exitCode: 0, stdout, stderr };
  }
  if (cli.code === 124) return fail('The sign-in was not finished within 10 minutes. Press "Sign in to AWS" to try again.', 124);
  if (cli.code !== 0) return fail(explainSignInError(cli.stderr) || `The sign-in did not work (exit code ${cli.code}).`, cli.code);
  return fail(explainCliError(me.stderr) || 'The sign-in finished, but AWS did not accept the credentials.', me.code);
}

/** What the CLI said when the sign-in itself failed, with advice for the causes this app knows. */
export function explainSignInError(stderr) {
  const text = String(stderr).trim();
  if (/SignInLocalDevelopmentAccess|not authorized|AccessDenied/i.test(text))
    return `${text}\nThe user you signed in as may not sign in for the AWS CLI. An administrator may, and so may a user with the AWS managed policy SignInLocalDevelopmentAccess.`;
  // After the browser step the CLI itself calls AWS. The browser may get there through a proxy
  // that the CLI knows nothing about.
  if (/Could not connect to the endpoint URL|Connect timeout on endpoint URL|Read timeout on endpoint URL|Failed to connect to proxy URL|SSL validation failed/i.test(text))
    return `${text}\nThe AWS CLI could not reach AWS from this PC, although your browser could. On a network that goes out through a proxy, the CLI needs to be told: close the app, set HTTPS_PROXY (and AWS_CA_BUNDLE if the network inspects HTTPS) and start the app from that same window. Your network administrator knows the values, and whether AWS may be reached at all.`;
  if (/invalid choice/i.test(text)) return `${text}\nThis AWS CLI has no "aws login" command. Update it to ${LOGIN_MIN_VERSION.join('.')} or newer.`;
  return text;
}
