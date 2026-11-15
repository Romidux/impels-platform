import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { StoreStudioDesktopPreview, StoreStudioMobilePreview } from "./StoreStudioPreview";
import { getStoreStudioData } from "@/app/dashboard/store/_lib/getStoreStudioData";

export async function StoreStudioSubpageShell({
  title,
  subtitle,
  slug,
  children,
}: {
  title: string;
  subtitle?: string;
  slug: string;
  children: React.ReactNode;
}) {
  /* No es una segunda consulta: getStoreStudioData está en cache() y la página
     que usa este marco ya lo llamó en el mismo pedido. */
  const { previewKey } = await getStoreStudioData();

  return (
    <div className="flex flex-col gap-6 animate-fade-in">
      {/* Header */}
      <div className="flex items-center gap-3 mt-2 sm:mt-4 mb-2">
        <Link
          href="/dashboard/store"
          className="p-2 -ml-2 rounded-xl hover:bg-neutral-100 text-neutral-400 hover:text-neutral-900 transition-colors flex-shrink-0"
        >
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <div>
          <h1 className="text-2xl font-semibold text-neutral-900 tracking-tight leading-tight">
            {title}
          </h1>
          {subtitle && (
            <p className="mt-2 text-base text-neutral-500 font-normal">{subtitle}</p>
          )}
        </div>
      </div>

      {/* En Tailwind 4 los espacios de un valor arbitrario van con guion bajo.
          Antes las dos columnas estaban separadas por una coma, que Tailwind 3
          convertía en espacio y Tailwind 4 ya no: el CSS resultante no era
          válido, el navegador lo descartaba y la grilla quedaba en una sola
          columna, con la vista previa caída al fondo de la página.

          (La clase vieja no se escribe acá a propósito: Tailwind lee también
          los comentarios y la volvería a generar.) */}
      <div className="grid min-h-0 grid-cols-1 gap-6 xl:grid-cols-[1fr_360px]">
        <div className="min-w-0 space-y-6">
          {children}
          <StoreStudioMobilePreview slug={slug} previewKey={previewKey} />
        </div>

        <StoreStudioDesktopPreview slug={slug} previewKey={previewKey} />
      </div>
    </div>
  );
}
