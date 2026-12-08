// Jalur pesan ke aplikasi: iframe di web, JavaScriptChannel "Volty" di WebView Android/iOS.
(function () {
  'use strict';

  window.office = {
    send(message) {
      if (window.Volty) window.Volty.postMessage(JSON.stringify(message));
      else window.parent.postMessage(message, window.location.origin);
    },
    on(handler) {
      window.addEventListener('message', (event) => {
        if (event.origin === window.location.origin && event.data) handler(event.data);
      });
      // aplikasi native memanggil ini lewat runJavaScript
      window.office_receive = handler;
    },
    parse(raw) {
      try {
        return raw ? JSON.parse(raw) : null;
      } catch (error) {
        return null;
      }
    },
  };
})();
