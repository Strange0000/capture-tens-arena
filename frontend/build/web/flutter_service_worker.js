'use strict';
const MANIFEST = 'flutter-app-manifest';
const TEMP = 'flutter-temp-cache';
const CACHE_NAME = 'flutter-app-cache';

const RESOURCES = {"assets/AssetManifest.bin": "2c74bfa19d5fdd938db8041fcd1a7dbe",
"assets/AssetManifest.bin.json": "65c493ce1282c0a5cc52bca039fbd5a3",
"assets/AssetManifest.json": "00577d17b69f75b1cd3542273368be78",
"assets/assets/audio/achievement.mp3": "f68d65dbe2f99e7157301ee635158b59",
"assets/assets/audio/achievement.wav": "f68d65dbe2f99e7157301ee635158b59",
"assets/assets/audio/button_tap.mp3": "b01d9d0a680eabc4d72a0d3dbb6d718f",
"assets/assets/audio/button_tap.wav": "b01d9d0a680eabc4d72a0d3dbb6d718f",
"assets/assets/audio/card_click.mp3": "45258b6419c7cc1ddf3b592dadcceea9",
"assets/assets/audio/card_click.wav": "45258b6419c7cc1ddf3b592dadcceea9",
"assets/assets/audio/card_deal.mp3": "bb3b1ea263cbbcb4b055d53a978a4861",
"assets/assets/audio/card_deal.wav": "bb3b1ea263cbbcb4b055d53a978a4861",
"assets/assets/audio/card_play.mp3": "258846c41de65ff10abf064abe135a93",
"assets/assets/audio/card_play.wav": "258846c41de65ff10abf064abe135a93",
"assets/assets/audio/card_shuffle.mp3": "221bf04f15979f2523586cd9b637adb5",
"assets/assets/audio/card_shuffle.wav": "221bf04f15979f2523586cd9b637adb5",
"assets/assets/audio/countdown.mp3": "3766a9634a28f625bdeb37c00b125fa4",
"assets/assets/audio/countdown.wav": "3766a9634a28f625bdeb37c00b125fa4",
"assets/assets/audio/emote.mp3": "67e607c435d7de22038a9a4a4e29ccff",
"assets/assets/audio/emote.wav": "67e607c435d7de22038a9a4a4e29ccff",
"assets/assets/audio/game_bgm.mp3": "0458f392c611b32d1a427d87c12358e1",
"assets/assets/audio/game_bgm.wav": "d4aefe4f104589cc57cb23725f9d7883",
"assets/assets/audio/lobby_bgm.mp3": "24b5d8fdbf67d1711cecd0e1a92496ee",
"assets/assets/audio/lobby_bgm.wav": "6fe9a51fca37627267056c6b5dcdc3ee",
"assets/assets/audio/match_lose.mp3": "9fab39f794d3f56b36274f630b926aa5",
"assets/assets/audio/match_lose.wav": "9fab39f794d3f56b36274f630b926aa5",
"assets/assets/audio/match_win.mp3": "ab2105723417c41ae463c3f85cfc7f35",
"assets/assets/audio/match_win.wav": "ab2105723417c41ae463c3f85cfc7f35",
"assets/assets/audio/power_suit.mp3": "5cfd149815031e488c6a1236690ce14e",
"assets/assets/audio/power_suit.wav": "5cfd149815031e488c6a1236690ce14e",
"assets/assets/audio/trick_win.mp3": "e19cf9a48a88925df0ef140452f11142",
"assets/assets/audio/trick_win.wav": "e19cf9a48a88925df0ef140452f11142",
"assets/assets/fonts/BarlowCondensed-600.ttf": "ad7a0b52e82788a674803c617602804d",
"assets/assets/fonts/BarlowCondensed-700.ttf": "e49e5407f837637e124a7ee6c6a54e0a",
"assets/assets/fonts/BarlowCondensed-800.ttf": "a78abd6ac73aa7d6cd295117b0020489",
"assets/assets/fonts/BarlowCondensed-900.ttf": "29407f15b9a0b275cf76893879f09297",
"assets/assets/fonts/SpaceGrotesk-400.ttf": "1590f1cda578615ceece2eadf3d5c15b",
"assets/assets/fonts/SpaceGrotesk-500.ttf": "4fb435f07dde99fcd0ed7c51392bdf59",
"assets/assets/fonts/SpaceGrotesk-600.ttf": "e553a4de3dac1dcef752ded878378352",
"assets/assets/fonts/SpaceGrotesk-700.ttf": "f0dcfa079b8130c1ff7a25772508dc50",
"assets/assets/images/app_icon.png": "ff665db61e8d8d5c328588ed8d4e4c65",
"assets/assets/images/arena_loading_bg.jpg": "822cf181d2ce867f230613641620fbe9",
"assets/assets/images/capture_tens_bg.png": "d59672108760975de617b59ca32ce98d",
"assets/assets/images/capture_tens_hero_emblem.jpg": "b90fb151a85a71e7cb7ce6b2fcc60226",
"assets/assets/images/esports_arena_bg.jpg": "f338d33fa5c3a75c0e78d1d9e96f2308",
"assets/assets/images/esports_poster_bots.jpg": "6aed7ac59acfa328f9d936feeca728e7",
"assets/assets/images/esports_poster_ranked.jpg": "365b3170d87e442c299f7b52d769ad7d",
"assets/assets/images/esports_poster_salon.jpg": "9ca8a171e1841e2e09e0d7e84ddd1b36",
"assets/assets/images/game_arena_bg.jpg": "daba97548c24ddc201c957470262d5a9",
"assets/assets/images/game_bg.png": "2af22ede7533610787c4cc5f9b67ee60",
"assets/assets/images/game_table_bg.png": "e48f329d1cc10c748785c1c218baabb7",
"assets/assets/images/lobby_bg.png": "e831bcccfc30cbad9482de37e43c1f91",
"assets/assets/images/lobby_hero_logo.png": "913cf1c7cc2986d64d508557bcf446c6",
"assets/assets/images/login_bg.png": "4fd5e6a6fca6213c5ae8d923b67a7924",
"assets/assets/images/matchmaking_bg.png": "5cf91947caf391eb0f864863558fff8a",
"assets/assets/images/match_starting_emblem.jpg": "794dcc4321d7a68d354b94f944620496",
"assets/assets/images/profile_banner.png": "5b3d01d3cda6ec45e32a5f92c9b887e7",
"assets/assets/images/profile_bg.png": "49d72356f0404a60cd2d41f810b24c76",
"assets/assets/images/rank_bronze.png": "232132b60f633b135159531e6b16a8bc",
"assets/assets/images/rank_diamond.png": "2fc8349c22fdc1ce3291da834f4b236e",
"assets/assets/images/rank_gold.png": "21f0c5562fcf746d7699196343178aca",
"assets/assets/images/rank_grandmaster.png": "4e0df896cd3bcbc5c84fd3b5cee66263",
"assets/assets/images/rank_iron.png": "1f68b2ca1e41f1ad02f33eafc0f7b016",
"assets/assets/images/rank_master.png": "837fc2210be53ce100883e1499969780",
"assets/assets/images/rank_platinum.png": "07d4b7b47bbe480d3ed5d05d130e51ed",
"assets/assets/images/rank_silver.png": "eb04e8a947ab143b02eb2ae9b388c39f",
"assets/assets/images/replay_bg.png": "88eb483e9d2ae59d897bbdb5cfecf4d5",
"assets/assets/images/splash_logo.png": "277c2c830599ff2a02c31cf225bd6005",
"assets/assets/images/suit_clubs.png": "445eddbfae4ba4ac06c882df2fa81147",
"assets/assets/images/suit_diamonds.png": "121442fc2951379591d2b62a03897d36",
"assets/assets/images/suit_hearts.png": "bcf9e975cd0267d940a7171d15312a97",
"assets/assets/images/suit_spades.png": "1527ace256c12cf1d962d0be50d69db7",
"assets/assets/images/velvet_card_back.jpg": "944c0fac45ce7225c1bdadc9e75578b2",
"assets/assets/images/velvet_crest_emblem.jpg": "a0ff8290ec23a2f94bcc7261f531c2bb",
"assets/assets/images/velvet_felt_texture.jpg": "99ff75158697d009c51783276406f0e4",
"assets/assets/images/velvet_game_room_bg.jpg": "bdd66e70240338c815a361465e25775b",
"assets/assets/images/velvet_lobby_room_bg.jpg": "dca33cba75331b8f3a6f1f17ff3d3d38",
"assets/assets/images/velvet_victory_trophy.jpg": "c7d5691d47e61ac710edd7550de434f9",
"assets/assets/images/vip_invite_seal.png": "4aef5fcc65d61045038d9f938d3f2672",
"assets/FontManifest.json": "f8cb48a3a2c9fa2203d428f58394145a",
"assets/fonts/MaterialIcons-Regular.otf": "91ac06624e5f0122b7268af9f4aecd06",
"assets/NOTICES": "951302a24b6197003a391efbacccd311",
"assets/packages/cupertino_icons/assets/CupertinoIcons.ttf": "33b7d9392238c04c131b6ce224e13711",
"assets/shaders/ink_sparkle.frag": "ecc85a2e95f5e9f53123dcaf8cb9b6ce",
"backend_config.js": "bf2384d4c1342159201ddc5d1929cc83",
"canvaskit/canvaskit.js": "728b2d477d9b8c14593d4f9b82b484f3",
"canvaskit/canvaskit.js.symbols": "bdcd3835edf8586b6d6edfce8749fb77",
"canvaskit/canvaskit.wasm": "7a3f4ae7d65fc1de6a6e7ddd3224bc93",
"canvaskit/chromium/canvaskit.js": "8191e843020c832c9cf8852a4b909d4c",
"canvaskit/chromium/canvaskit.js.symbols": "b61b5f4673c9698029fa0a746a9ad581",
"canvaskit/chromium/canvaskit.wasm": "f504de372e31c8031018a9ec0a9ef5f0",
"canvaskit/skwasm.js": "ea559890a088fe28b4ddf70e17e60052",
"canvaskit/skwasm.js.symbols": "e72c79950c8a8483d826a7f0560573a1",
"canvaskit/skwasm.wasm": "39dd80367a4e71582d234948adc521c0",
"favicon.png": "5dcef449791fa27946b3d35ad8803796",
"flutter.js": "83d881c1dbb6d6bcd6b42e274605b69c",
"flutter_bootstrap.js": "0a79c14d8a1989b3848c60d5a65cb241",
"icons/Icon-192.png": "ac9a721a12bbc803b44f645561ecb1e1",
"icons/Icon-512.png": "96e752610906ba2a93c65f8abe1645f1",
"icons/Icon-maskable-192.png": "c457ef57daa1d16f64b27b786ec2ea3c",
"icons/Icon-maskable-512.png": "301a7604d45b3e739efc881eb04896ea",
"index.html": "f741e47fab9dd25bf219f9052a057090",
"/": "f741e47fab9dd25bf219f9052a057090",
"main.dart.js": "eb59160e4f8687c54d89f2ac81be3b86",
"manifest.json": "763c2ba5a349ff516ed6e912dac7dc0f",
"version.json": "0f3bb3f113ed2cadb7bbc0cc7b8b9542"};
// The application shell files that are downloaded before a service worker can
// start.
const CORE = ["main.dart.js",
"index.html",
"flutter_bootstrap.js",
"assets/AssetManifest.bin.json",
"assets/FontManifest.json"];

// During install, the TEMP cache is populated with the application shell files.
self.addEventListener("install", (event) => {
  self.skipWaiting();
  return event.waitUntil(
    caches.open(TEMP).then((cache) => {
      return cache.addAll(
        CORE.map((value) => new Request(value, {'cache': 'reload'})));
    })
  );
});
// During activate, the cache is populated with the temp files downloaded in
// install. If this service worker is upgrading from one with a saved
// MANIFEST, then use this to retain unchanged resource files.
self.addEventListener("activate", function(event) {
  return event.waitUntil(async function() {
    try {
      var contentCache = await caches.open(CACHE_NAME);
      var tempCache = await caches.open(TEMP);
      var manifestCache = await caches.open(MANIFEST);
      var manifest = await manifestCache.match('manifest');
      // When there is no prior manifest, clear the entire cache.
      if (!manifest) {
        await caches.delete(CACHE_NAME);
        contentCache = await caches.open(CACHE_NAME);
        for (var request of await tempCache.keys()) {
          var response = await tempCache.match(request);
          await contentCache.put(request, response);
        }
        await caches.delete(TEMP);
        // Save the manifest to make future upgrades efficient.
        await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
        // Claim client to enable caching on first launch
        self.clients.claim();
        return;
      }
      var oldManifest = await manifest.json();
      var origin = self.location.origin;
      for (var request of await contentCache.keys()) {
        var key = request.url.substring(origin.length + 1);
        if (key == "") {
          key = "/";
        }
        // If a resource from the old manifest is not in the new cache, or if
        // the MD5 sum has changed, delete it. Otherwise the resource is left
        // in the cache and can be reused by the new service worker.
        if (!RESOURCES[key] || RESOURCES[key] != oldManifest[key]) {
          await contentCache.delete(request);
        }
      }
      // Populate the cache with the app shell TEMP files, potentially overwriting
      // cache files preserved above.
      for (var request of await tempCache.keys()) {
        var response = await tempCache.match(request);
        await contentCache.put(request, response);
      }
      await caches.delete(TEMP);
      // Save the manifest to make future upgrades efficient.
      await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
      // Claim client to enable caching on first launch
      self.clients.claim();
      return;
    } catch (err) {
      // On an unhandled exception the state of the cache cannot be guaranteed.
      console.error('Failed to upgrade service worker: ' + err);
      await caches.delete(CACHE_NAME);
      await caches.delete(TEMP);
      await caches.delete(MANIFEST);
    }
  }());
});
// The fetch handler redirects requests for RESOURCE files to the service
// worker cache.
self.addEventListener("fetch", (event) => {
  if (event.request.method !== 'GET') {
    return;
  }
  var origin = self.location.origin;
  var key = event.request.url.substring(origin.length + 1);
  // Redirect URLs to the index.html
  if (key.indexOf('?v=') != -1) {
    key = key.split('?v=')[0];
  }
  if (event.request.url == origin || event.request.url.startsWith(origin + '/#') || key == '') {
    key = '/';
  }
  // If the URL is not the RESOURCE list then return to signal that the
  // browser should take over.
  if (!RESOURCES[key]) {
    return;
  }
  // If the URL is the index.html, perform an online-first request.
  if (key == '/') {
    return onlineFirst(event);
  }
  event.respondWith(caches.open(CACHE_NAME)
    .then((cache) =>  {
      return cache.match(event.request).then((response) => {
        // Either respond with the cached resource, or perform a fetch and
        // lazily populate the cache only if the resource was successfully fetched.
        return response || fetch(event.request).then((response) => {
          if (response && Boolean(response.ok)) {
            cache.put(event.request, response.clone());
          }
          return response;
        });
      })
    })
  );
});
self.addEventListener('message', (event) => {
  // SkipWaiting can be used to immediately activate a waiting service worker.
  // This will also require a page refresh triggered by the main worker.
  if (event.data === 'skipWaiting') {
    self.skipWaiting();
    return;
  }
  if (event.data === 'downloadOffline') {
    downloadOffline();
    return;
  }
});
// Download offline will check the RESOURCES for all files not in the cache
// and populate them.
async function downloadOffline() {
  var resources = [];
  var contentCache = await caches.open(CACHE_NAME);
  var currentContent = {};
  for (var request of await contentCache.keys()) {
    var key = request.url.substring(origin.length + 1);
    if (key == "") {
      key = "/";
    }
    currentContent[key] = true;
  }
  for (var resourceKey of Object.keys(RESOURCES)) {
    if (!currentContent[resourceKey]) {
      resources.push(resourceKey);
    }
  }
  return contentCache.addAll(resources);
}
// Attempt to download the resource online before falling back to
// the offline cache.
function onlineFirst(event) {
  return event.respondWith(
    fetch(event.request).then((response) => {
      return caches.open(CACHE_NAME).then((cache) => {
        cache.put(event.request, response.clone());
        return response;
      });
    }).catch((error) => {
      return caches.open(CACHE_NAME).then((cache) => {
        return cache.match(event.request).then((response) => {
          if (response != null) {
            return response;
          }
          throw error;
        });
      });
    })
  );
}
