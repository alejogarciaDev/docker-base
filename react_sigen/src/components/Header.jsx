import React, { useState, useEffect } from "react";
import { Link, useNavigate } from "react-router-dom";
import { getPanelesAutorizadosUser, logoutUser } from "../utils/auth";
import ProfileModal from "./ProfileModal";

export default function Header({ title, onMenuToggle, onProfileClick }) {
    const [user, setUser] = useState({});
    const [dropdownOpen, setDropdownOpen] = useState(false);
    const [profileOpen, setProfileOpen] = useState(false);
    const [authorizedPanels, setAuthorizedPanels] = useState([]);
    const navigate = useNavigate();

    useEffect(() => {
        const u = JSON.parse(localStorage.getItem("user") || "{}");
        setUser(u);
        setAuthorizedPanels(getPanelesAutorizadosUser(u));

        // Cerrar dropdown al hacer clic fuera
        const clickHandler = () => setDropdownOpen(false);
        document.addEventListener("click", clickHandler);
        return () => document.removeEventListener("click", clickHandler);
    }, []);

    const toggleDropdown = (e) => {
        e.stopPropagation();
        setDropdownOpen(!dropdownOpen);
    };

    return (
        <header className="main-header">
            <div className="header-left-group">
                <button className="hamburger-btn" onClick={onMenuToggle}>☰</button>
            </div>
            <div className="title-header" id="school-name">{title}</div>
            
            <div style={{ display: "flex", alignItems: "center", gap: "10px" }}>
                {(user.roleName === "superadmin" || user.email === "alejogarcia.dev@gmail.com") && (
                    <select
                        className="btn btn-secondary"
                        style={{ padding: "8px 12px", fontSize: "0.85rem", background: "var(--card-bg)", color: "var(--text-color)" }}
                        value={localStorage.getItem("selected_school_api_url") || "http://95.111.251.178:8001"}
                        onChange={(e) => {
                            localStorage.setItem("selected_school_api_url", e.target.value);
                            localStorage.setItem("SIGEN_API_BASE", e.target.value);
                            window.location.reload();
                        }}
                    >
                        <option value="http://95.111.251.178:8001">🏫 Colegio 2 (T1)</option>
                        <option value="https://8926806048f8b8.lhr.life">🏫 Colegio 1 (Técnica 1)</option>
                    </select>
                )}

                <div className="dash-switcher" style={{ position: "relative" }}>
                    <button className="btn btn-secondary" onClick={toggleDropdown} style={{ padding: "8px 16px", fontSize: "0.85rem" }}>
                        🎛️ Cambiar Panel ▼
                    </button>
                    
                    {dropdownOpen && (
                        <div className="dash-dropdown show" style={{ position: "absolute", top: "100%", right: 0, zIndex: 1100 }}>
                            {authorizedPanels.map((p) => {
                                const currentPath = window.location.pathname;
                                const isCurrent = currentPath === p.url;
                                return (
                                    <Link 
                                        key={p.id} 
                                        to={p.url} 
                                        style={{ 
                                            color: isCurrent ? "var(--accent-gold)" : "",
                                            fontWeight: isCurrent ? "bold" : ""
                                        }}
                                    >
                                        {isCurrent ? "✓ " : "➡ "}{p.name}
                                    </Link>
                                );
                            })}
                        </div>
                    )}
                </div>
                
                <button 
                    className="btn btn-secondary" 
                    onClick={onProfileClick ? onProfileClick : () => setProfileOpen(true)}
                    style={{ padding: "8px 16px", fontSize: "0.85rem" }}
                >
                    👤 Mi Perfil
                </button>
                
                <button 
                    onClick={logoutUser} 
                    className="btn btn-secondary" 
                    style={{ padding: "8px 16px", fontSize: "0.85rem" }}
                >
                    Cerrar Sesión
                </button>
            </div>

            <ProfileModal 
                isOpen={profileOpen} 
                onClose={() => setProfileOpen(false)} 
                user={user} 
            />
        </header>
    );
}
