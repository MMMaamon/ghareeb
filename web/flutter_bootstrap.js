{{flutter_js}}
{{flutter_build_config}}
// Serve the release fonts and renderer from this same origin.
const config = {canvasKitBaseUrl:"canvaskit/",fontFallbackBaseUrl:"assets/fallback/"};
if (window.ghareebStartup) {
  window.ghareebStartup.launch(config);
} else {
  // A cached older index may still receive the new bootstrap.
  _flutter.loader.load({config});
}
