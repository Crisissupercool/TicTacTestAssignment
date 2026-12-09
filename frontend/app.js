const config = window.TICTACTEST_CONFIG || {};

document.getElementById('console').src = config.consoleUrl;

// Hinweis auf jeder Umgebung ausser prod; der Name kommt aus config.js, nicht aus dem Artefakt
if (config.environment && config.environment !== 'prod') {
  const banner = document.createElement('div');
  banner.className = 'env-banner';
  banner.textContent = config.environment.toUpperCase();
  document.body.prepend(banner);
}

async function showVersion(elementId, url) {
  const element = document.getElementById(elementId);
  try {
    const response = await fetch(url, { cache: 'no-store' });
    if (!response.ok) {
      throw new Error('HTTP ' + response.status);
    }
    element.textContent = (await response.text()).trim();
  } catch (error) {
    element.textContent = 'unbekannt';
    console.error('Version von ' + url + ' nicht lesbar:', error);
  }
}

showVersion('frontend-version', 'version.txt');
showVersion('backend-version', config.versionUrl);
