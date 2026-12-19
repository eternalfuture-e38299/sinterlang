// Progressive enhancement: highlight Sinter code blocks on the static pages.
import { highlightCodeBlocks } from './sinter-syntax.js';

function run() {
  highlightCodeBlocks(document);
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', run, { once: true });
} else {
  run();
}
