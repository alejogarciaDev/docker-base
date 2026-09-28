import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
import App from './App.jsx'

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <App />
  </StrictMode>,
)

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/sistema/service-worker.js').then(
      (registration) => {
        console.log('PWA ServiceWorker registrado con éxito:', registration.scope);
      },
      (err) => {
        console.log('Error al registrar PWA ServiceWorker:', err);
      }
    );
  });
}
