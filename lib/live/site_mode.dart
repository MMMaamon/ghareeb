/// The one address this build belongs to. Shared links, the connected mode and
/// the public package all follow it. Set another host when building for it:
/// `--dart-define=GHAREEB_HOST=example.workers.dev`.
const siteHost = String.fromEnvironment(
  'GHAREEB_HOST',
  defaultValue: 'ghareeb-community.lastinglapis1.chatgpt.site',
);

bool isGhareebSite(Uri url) =>
    url.scheme == 'https' && url.port == 443 && url.host == siteHost;
