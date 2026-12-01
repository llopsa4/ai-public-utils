import { generate } from './core.mjs?v=0b109b408a71';
self.onmessage = ({ data }) => {
  try {
    const result = generate(data.state, data.month, { timeMs: data.timeMs, keepManual: data.keepManual !== false, onProgress: proposal => self.postMessage({ type: 'progress', ...proposal }) });
    self.postMessage({ type: 'done', ...result });
  } catch (error) { self.postMessage({ type: 'error', message: error.message }); }
};
