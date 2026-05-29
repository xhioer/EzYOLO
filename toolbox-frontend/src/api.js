const apiBase = (import.meta.env.VITE_API_BASE_URL || "").replace(/\/+$/, "");

export const endpoints = {
  cameraMode: "/api/camera-mode",
  captureAndDetect: "/api/capture-and-detect",
  detectUpload: "/api/detect-upload",
  livePreview: "/api/live-preview",
  asyncResult: (taskId) => `/api/async-result/${taskId}`,
  liveFrame: (cameraIndex) => `/api/live-frame?camera_index=${cameraIndex}`,
  liveStream: (cameraIndex) => `/api/live-stream?camera_index=${cameraIndex}`,
};

export function apiUrl(path) {
  if (!apiBase) return path;
  return `${apiBase}${path}`;
}

export function withTs(url) {
  const sep = url.includes("?") ? "&" : "?";
  return `${url}${sep}t=${Date.now()}`;
}

export async function fetchJsonWithTimeout(url, options = {}, timeoutMs = 20000) {
  const controller = new AbortController();
  const timerId = window.setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(apiUrl(url), { ...options, signal: controller.signal });
    let data = {};
    try {
      data = await res.json();
    } catch (_e) {
      data = {};
    }
    return { res, data };
  } finally {
    window.clearTimeout(timerId);
  }
}

export function fileUrl(path) {
  if (!path) return "";
  return withTs(apiUrl(path));
}
