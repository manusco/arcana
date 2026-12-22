// Replace the previous Flutter caching worker without clearing browser data,
// deleting caches, or reloading a player's active game.
self.addEventListener('install', (event) => {
    event.waitUntil(self.skipWaiting());
});
self.addEventListener('activate', (event) => {
    event.waitUntil(self.registration.unregister());
});
