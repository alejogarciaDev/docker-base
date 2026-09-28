export async function apiFetch(path, options = {}) {
    const API_BASE = localStorage.getItem("selected_school_api_url") || localStorage.getItem("SIGEN_API_BASE") || "http://95.111.251.178:8001";
    const token = localStorage.getItem("auth_token") || localStorage.getItem("token");

    const headers = {
        "bypass-tunnel-reminder": "true",
        ...options.headers
    };

    if (!(options.body instanceof FormData)) {
        headers["Content-Type"] = "application/json";
    }

    if (token) {
        headers["Authorization"] = `Bearer ${token}`;
    }

    const fullUrl = path.startsWith("http") ? path : `${API_BASE.replace(/\/$/, '')}${path}`;
    const res = await fetch(fullUrl, {
        ...options,
        headers
    });

    if (res.status === 401) {
        throw new Error("Acceso no autorizado (401)");
    }

    if (!res.ok) {
        const text = await res.text().catch(() => "");
        let detail = `Error de servidor (${res.status})`;
        if (text) {
            try {
                const errData = JSON.parse(text);
                detail = errData.detail || errData.message || detail;
            } catch (_) {}
        }
        throw new Error(detail);
    }

    const text = await res.text();
    if (!text || !text.trim()) return {};
    try {
        return JSON.parse(text);
    } catch (_) {
        return {};
    }
}
