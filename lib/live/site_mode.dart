bool isGhareebSite(Uri url) =>
    url.scheme == 'https' &&
    url.port == 443 &&
    url.host == 'ghareeb-community.lastinglapis1.chatgpt.site';
