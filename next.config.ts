import type { NextConfig } from "next";

/* Política de seguridad de contenido. Lo único que cambia entre rutas es quién
   puede mostrar la página dentro de un marco (`frame-ancestors`), así que el
   resto se arma una sola vez. */
function contentSecurityPolicy(frameAncestors: "'none'" | "'self'") {
  return [
    "default-src 'self'",
    "script-src 'self' 'unsafe-eval' 'unsafe-inline' https://www.googletagmanager.com https://connect.facebook.net",
    "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
    "font-src 'self' https://fonts.gstatic.com",
    "img-src 'self' data: blob: https://*.supabase.co",
    "connect-src 'self' https://*.supabase.co wss://*.supabase.co",
    `frame-ancestors ${frameAncestors}`,
  ].join("; ");
}

const nextConfig: NextConfig = {
  images: {
    remotePatterns: [
      {
        protocol: "https",
        hostname: "*.supabase.co",
        port: "",
        pathname: "/storage/v1/object/public/**",
      },
    ],
  },
  // Allow subdomain-based routing in production
  async headers() {
    return [
      {
        source: "/(.*)",
        headers: [
          {
            key: "X-Content-Type-Options",
            value: "nosniff",
          },
          {
            key: "X-Frame-Options",
            value: "DENY",
          },
          {
            key: "Referrer-Policy",
            value: "strict-origin-when-cross-origin",
          },
          {
            key: "Permissions-Policy",
            value: "camera=(), microphone=(), geolocation=()",
          },
          {
            key: "Content-Security-Policy",
            value: contentSecurityPolicy("'none'"),
          },
        ],
      },
      {
        source: "/store/:path*",
        headers: [
          {
            key: "Cache-Control",
            value: "public, s-maxage=60, stale-while-revalidate=300",
          },
          /* La tienda pública es la única parte de la app que se muestra dentro
             de un marco: la vista previa de "Mi Tienda" la carga en un iframe.
             Con el DENY general de arriba el navegador se negaba a dibujarla y
             la vista previa quedaba en blanco.

             Se permite solo al mismo sitio ('self' / SAMEORIGIN): el panel puede
             enmarcar la tienda, otra web no. Cuando dos entradas ponen la misma
             cabecera para una ruta, Next se queda con la última, así que estas
             dos pisan a las generales solo en /store. */
          {
            key: "X-Frame-Options",
            value: "SAMEORIGIN",
          },
          {
            key: "Content-Security-Policy",
            value: contentSecurityPolicy("'self'"),
          },
        ],
      },
    ];
  },
};

export default nextConfig;
