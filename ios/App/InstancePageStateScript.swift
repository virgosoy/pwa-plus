import Foundation

/// JavaScript injected into instance WebViews to preserve page state across
/// instance switches. State lives on the page's `window` so it travels with
/// the document and is naturally discarded when the page navigates or the
/// WebView is recreated.
enum InstancePageStateScript {
    private static let storageKey = "__pwaPlusPageState"
    private static let shellBlurredKey = "__pwaPlusShellBlurred"
    private static let blurListenerInstalledKey = "__pwaPlusBlurredListenerInstalled"
    private static let focusMarkerAttribute = "data-pwa-plus-focus-marker"

    /// Records `scrollX`/`scrollY` and marks the currently focused element,
    /// then blurs it so the page keyboard dismisses. The marker survives a
    /// later capture while the page is still blurred by the shell, so a
    /// switch-away after dismissing the keyboard keeps the recorded focus.
    static func capture() -> String {
        """
        (function() {
          var ATTR = '\(focusMarkerAttribute)';
          var STORAGE = '\(storageKey)';
          var BLURRED = '\(shellBlurredKey)';
          var LISTENER = '\(blurListenerInstalledKey)';

          var active = document.activeElement;
          var hasFocus = !!(active && active !== document.body && active !== document.documentElement);
          var previous = window[STORAGE];
          var shellBlurred = window[BLURRED] === true;

          function clearMarkers() {
            var marked = document.querySelectorAll('[' + ATTR + ']');
            for (var i = 0; i < marked.length; i++) {
              marked[i].removeAttribute(ATTR);
            }
          }

          var marker = null;
          if (hasFocus) {
            clearMarkers();
            marker = 'pwa-plus-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2);
            active.setAttribute(ATTR, marker);
          } else if (shellBlurred && previous && previous.focusMarker) {
            marker = previous.focusMarker;
          } else {
            clearMarkers();
          }

          window[STORAGE] = {
            scrollX: typeof window.scrollX === 'number' ? window.scrollX : (window.pageXOffset || 0),
            scrollY: typeof window.scrollY === 'number' ? window.scrollY : (window.pageYOffset || 0),
            focusMarker: marker
          };

          if (hasFocus && typeof active.blur === 'function') {
            active.blur();
            window[BLURRED] = true;
            if (!window[LISTENER]) {
              window[LISTENER] = true;
              document.addEventListener('focusin', function() {
                window[BLURRED] = false;
              }, true);
            }
          }

          return true;
        })();
        """
    }

    /// Restores the recorded scroll position and consumes the stored state.
    /// When `restoreInputFocus` is true the marked element is focused again;
    /// `completion` receives `true` only when an element actually took focus.
    static func restore(restoreInputFocus: Bool) -> String {
        let restoreFocusLiteral = restoreInputFocus ? "true" : "false"
        return """
        (function() {
          var ATTR = '\(focusMarkerAttribute)';
          var STORAGE = '\(storageKey)';
          var state = window[STORAGE];
          if (!state) { return false; }
          window[STORAGE] = null;
          window['\(shellBlurredKey)'] = false;

          var x = typeof state.scrollX === 'number' ? state.scrollX : 0;
          var y = typeof state.scrollY === 'number' ? state.scrollY : 0;
          try {
            window.scrollTo({ left: x, top: y, behavior: 'instant' });
          } catch (error) {
            window.scrollTo(x, y);
          }

          if (\(restoreFocusLiteral) && state.focusMarker) {
            var marked = document.querySelectorAll('[' + ATTR + ']');
            for (var i = 0; i < marked.length; i++) {
              var target = marked[i];
              if (target.getAttribute(ATTR) === state.focusMarker) {
                if (typeof target.focus === 'function') {
                  target.focus({ preventScroll: true });
                }
                return document.activeElement === target;
              }
            }
          }
          return false;
        })();
        """
    }
}
