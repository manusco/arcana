// The legacy recovery page must load the new Arcana bundle even if an old
// Flutter offline service worker still controls the previous game URL.
(async () => {
    const base = new URL(document.baseURI);
    const expected = new URL('flutter_service_worker.js', base);
    const ownsWorker = (worker) => {
        if (!worker) return false;
        const source = new URL(worker.scriptURL);
        return source.origin === expected.origin && source.pathname === expected.pathname;
    };
    const reloadFlag = 'arcana-recovery-reload';
    const address = new URL(window.location.href);
    const showUpdateMessage = () => {
        document.getElementById('arcana-recovery-update').hidden = false;
    };
    try {
        const workers = navigator.serviceWorker;
        if (workers) {
            const controlled = ownsWorker(workers.controller);
            try {
                for (const registration of await workers.getRegistrations()) {
                    if (registration.scope === base.href &&
                        [registration.active, registration.waiting, registration.installing].some(ownsWorker)) {
                        await registration.unregister();
                    }
                }
            } catch (error) {
                if (controlled) throw error;
            }
            if (controlled && ownsWorker(workers.controller)) {
                // Unregistering leaves a running page controlled until reload.
                if (address.searchParams.has(reloadFlag)) {
                    showUpdateMessage();
                    return;
                }
                address.searchParams.set(reloadFlag, '1');
                window.location.replace(address.href);
                return;
            }
        }
        if (address.searchParams.has(reloadFlag)) {
            address.searchParams.delete(reloadFlag);
            window.history.replaceState(null, '', address.href);
        }
        const bootstrap = document.createElement('script');
        bootstrap.src = new URL('flutter_bootstrap.js', base).href;
        bootstrap.async = true;
        document.body.append(bootstrap);
    } catch (error) {
        console.error('Arcana recovery initialization failed', error);
        showUpdateMessage();
    }
})();
