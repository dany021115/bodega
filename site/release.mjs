// Finds the download files of Bodega's latest release (LP2). The list, not
// `/releases/latest`: the engine's and the host libraries' releases live in the
// same repo, as the app's update check knows (update_repository_impl.dart).
export const RELEASES =
  'https://api.github.com/repos/dany021115/bodega/releases?per_page=30';

const APP_TAG = /^v\d+\.\d+\.\d+$/;

/// The newest app release (`vX.Y.Z`, no draft, no prerelease) that has a file
/// ending in `suffix`, newest first as the API lists them: while a release's
/// Mac files are still uploading, the DMG comes from the one before.
export function pick(releases, suffix) {
  for (const r of releases) {
    if (r.draft || r.prerelease || !APP_TAG.test(r.tag_name)) continue;
    const asset = r.assets.find((a) => a.name.endsWith(suffix));
    if (asset) {
      return {
        version: r.tag_name.slice(1),
        url: asset.browser_download_url,
        size: asset.size,
        date: r.published_at,
      };
    }
  }
  return null;
}

/// The visitor's system for the hero button: 'mac', 'linux', 'windows' or 'other'.
/// Chrome tells it in `userAgentData`; Safari and Firefox only in the
/// user agent.
export function systemOf(nav) {
  const platform = nav.userAgentData?.platform ?? nav.userAgent;
  // An iPad's Safari says "Macintosh" too, but has a touch screen.
  if (/Mac/i.test(platform)) return nav.maxTouchPoints > 1 ? 'other' : 'mac';
  if (/Linux/i.test(platform) && !/Android/i.test(nav.userAgent)) return 'linux';
  if (/Windows/i.test(platform)) return 'windows';
  return 'other';
}

/// The release list, or an empty one when GitHub can't be reached.
export async function releases() {
  try {
    const response = await fetch(RELEASES, {
      headers: { Accept: 'application/vnd.github+json' },
    });
    return response.ok ? await response.json() : [];
  } catch {
    return [];
  }
}
