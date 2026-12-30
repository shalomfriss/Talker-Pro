{{flutter_js}}
{{flutter_build_config}}

// Flutter precaches index.html. Cache the site's root URL once the first
// visit is controlled so it can also be reopened offline.
const worker = navigator.serviceWorker;
if (worker) {
  const cacheAppRoot = () => {
    if (worker.controller) {
      fetch(document.baseURI).catch(() => {});
    }
  };
  worker.addEventListener('controllerchange', cacheAppRoot);
  cacheAppRoot();
}

_flutter.loader.load({
  config: { fontFallbackBaseUrl: 'fonts/' },
  serviceWorkerSettings: { serviceWorkerVersion: {{flutter_service_worker_version}} },
});
