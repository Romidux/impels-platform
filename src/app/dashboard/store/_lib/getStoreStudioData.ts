import { cache } from "react";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

/* Huella corta de un texto (FNV-1a). No es para seguridad: solo hace falta que
   cambie cuando cambia el contenido. */
function fingerprint(text: string): string {
  let hash = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193);
  }
  return (hash >>> 0).toString(36);
}

/* Envuelto en `cache()` para que la página y el marco de "Mi Tienda"
   (StoreStudioSubpageShell) compartan una sola ida a la base por pedido: los
   dos lo llaman, se ejecuta una vez. */
export const getStoreStudioData = cache(async () => {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) redirect("/login");

  const { data: store } = await supabase
    .from("stores")
    .select("*, store_settings(*), store_branding(*)")
    .eq("owner_id", user.id)
    .single();

  if (!store) redirect("/onboarding");

  const { data: sections } = await supabase
    .from("store_sections_visibility")
    .select("*")
    .eq("store_id", store.id)
    .order("sort_order");

  const settings = Array.isArray(store.store_settings)
    ? store.store_settings[0]
    : store.store_settings;

  const branding = Array.isArray(store.store_branding)
    ? store.store_branding[0]
    : store.store_branding;

  /* Cambia cada vez que cambia algo de lo que la tienda muestra. La vista
     previa lo usa como `key` del iframe: al guardar, el formulario llama a
     router.refresh(), esta huella cambia y React vuelve a montar el iframe, que
     así recarga la tienda con lo recién guardado. Sin esto la vista previa
     seguía mostrando la versión anterior hasta recargar la página a mano. */
  const previewKey = fingerprint(
    JSON.stringify({
      name: store.name,
      description: store.description,
      slug: store.slug,
      settings,
      branding,
      sections,
    })
  );

  return {
    store,
    settings,
    branding,
    sections: sections || [],
    previewKey,
  };
});
