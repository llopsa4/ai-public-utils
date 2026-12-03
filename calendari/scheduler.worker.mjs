import { generate } from './core.mjs?v=3d11f0f4854c';
self.onmessage = ({ data }) => {
  try {
    const result = generate(data.state, data.month, { timeMs: data.timeMs, keepManual: data.keepManual !== false, onProgress: proposal => self.postMessage({ type: 'progress', ...proposal }) });
    self.postMessage({ type: 'done', ...result });
  } catch (error) { self.postMessage({ type: 'error', message: error.message }); }
};
