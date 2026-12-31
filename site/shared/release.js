/* The one place to change for a new release. Without JavaScript every
   download link still opens the latest release page on GitHub. */
const RELEASE = { version: '1.1.0', arm64: '18.8 MB', arm32: '16.4 MB' };
{
  const base = `https://github.com/Natnael-Dev/SantimMap/releases/download/v${RELEASE.version}/SantimMap-${RELEASE.version}-`;
  for (const a of document.querySelectorAll('a[data-apk]')) a.href = `${base}${a.dataset.apk}.apk`;
  for (const e of document.querySelectorAll('[data-release]')) e.textContent = RELEASE[e.dataset.release];
}
