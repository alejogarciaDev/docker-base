export async function apiFetch(path, options = {}) {
    const API_BASE = localStorage.getItem("SIGEN_API_BASE") || "http://127.0.0.1:8001";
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

    const fullUrl = path.startsWith("http") ? path : `${API_BASE}${path}`;
    const res = await fetch(fullUrl, {
        ...options,
        headers
    });

    if (res.status === 401) {
        // Redirigir al login si el token no es válido o expiró en el servidor
        localStorage.removeItem("auth_token");
        localStorage.removeItem("token");
        window.location.hash = "#/login";
        throw new Error("Sesión no autorizada o expirada");
    }

    if (!res.ok) {
        const errData = await res.json().catch(() => ({ detail: "Error en la petición" }));
        throw new Error(errData.detail || errData.message || "Error de servidor");
    }

    return res.json();
}
