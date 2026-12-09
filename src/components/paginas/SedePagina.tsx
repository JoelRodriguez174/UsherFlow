'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { LogOut } from 'lucide-react';
import { Boton } from '@/components/ui/Boton';
import { MarcaICC } from '@/components/ui/MarcaICC';
import { SedePanel } from '@/components/sede/SedePanel';

type EventoPastor = {
  id: string;
  nombre: string;
  fecha_limite: string | null;
  abierto: boolean;
};

type EstadoAcceso =
  | { tipo: 'cargando' }
  | { tipo: 'autenticado'; sedeNombre: string; eventos: EventoPastor[] }
  | { tipo: 'error' }
  | { tipo: 'sin_sesion' };

/**
 * Pantalla del pastor de sede: usa la sesión autenticada con 2FA (cookies HttpOnly vía /api/sede/sesion).
 * Si no hay sesión, ofrece ingresar con su cuenta de sede.
 */
export function SedePagina() {
  const router = useRouter();
  const [acceso, setAcceso] = useState<EstadoAcceso>({ tipo: 'cargando' });
  const [eventoId, setEventoId] = useState<string | null>(null);
  const [saliendo, setSaliendo] = useState(false);
  const abortRef = useRef<AbortController | null>(null);

  const comprobar = useCallback(async () => {
    abortRef.current?.abort();
    const ctrl = new AbortController();
    abortRef.current = ctrl;
    setAcceso({ tipo: 'cargando' });
    try {
      const res = await fetch('/api/sede/sesion', { signal: ctrl.signal });
      if (ctrl.signal.aborted) return;
      if (res.status === 401) {
        setAcceso({ tipo: 'sin_sesion' });
        return;
      }
      if (!res.ok) {
        setAcceso({ tipo: 'error' });
        return;
      }
      const data = (await res.json()) as {
        autenticado?: boolean;
        sede?: { nombre?: string };
        eventos?: EventoPastor[];
      };
      if (ctrl.signal.aborted) return;
      if (data.autenticado) {
        const lista = Array.isArray(data.eventos) ? data.eventos : [];
        setAcceso({ tipo: 'autenticado', sedeNombre: data.sede?.nombre ?? 'Mi sede', eventos: lista });
        if (lista[0]) setEventoId(lista[0].id);
        return;
      }
      setAcceso({ tipo: 'sin_sesion' });
    } catch {
      if (ctrl.signal.aborted) return;
      setAcceso({ tipo: 'error' });
    }
  }, []);

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect -- carga inicial de sesión desde el servidor
    void comprobar();
    return () => {
      abortRef.current?.abort();
    };
  }, [comprobar]);

  const manejarSesionExpirada = useCallback(() => {
    router.replace('/');
  }, [router]);

  async function cerrarSesion() {
    if (saliendo) return;
    setSaliendo(true);
    try {
      await fetch('/api/sede/auth/salir', { method: 'POST' });
    } finally {
      router.replace('/');
    }
  }

  return (
    <>
      <header className="safe-top border-b border-borde bg-superficie px-4 pb-3">
        <div className="mx-auto flex w-full max-w-md items-center justify-between gap-3 lg:max-w-7xl">
          <MarcaICC subtitulo="Portal de Sedes" />
          {acceso.tipo === 'autenticado' && (
            <button
              type="button"
              disabled={saliendo}
              onClick={() => void cerrarSesion()}
              className="inline-flex min-h-11 items-center gap-1.5 rounded-xl border border-borde px-3 text-sm font-medium text-texto-suave transition-colors hover:border-texto-suave hover:text-texto"
            >
              <LogOut aria-hidden="true" className="size-4 shrink-0" />
              {saliendo ? 'Saliendo…' : 'Cerrar sesión'}
            </button>
          )}
        </div>
      </header>

      {acceso.tipo === 'cargando' && (
        <main className="mx-auto flex w-full max-w-md flex-col gap-3 px-4 py-8">
          <p role="status" className="text-base text-texto-suave">
            Cargando…
          </p>
        </main>
      )}

      {acceso.tipo === 'error' && (
        <main className="mx-auto flex w-full max-w-md flex-col gap-4 px-4 py-10">
          <p role="alert" className="rounded-2xl border border-peligro bg-superficie-alta p-4 text-base text-texto">
            No pudimos comprobar tu sesión. Revisá tu conexión y probá de nuevo.
          </p>
          <Boton variante="secundario" onClick={() => void comprobar()}>
            Probar de nuevo
          </Boton>
        </main>
      )}

      {acceso.tipo === 'sin_sesion' && (
        <main className="mx-auto flex w-full max-w-md flex-col gap-4 px-4 py-10">
          <h1 className="font-titulo text-3xl text-texto">Ingresá con tu cuenta de sede</h1>
          <p className="text-base text-texto-suave">
            Para ver el mapa y reservar lugares para tu sede necesitás iniciar sesión con tu email autorizado y el código de verificación.
          </p>
          <Link
            href="/"
            className="inline-flex min-h-12 items-center justify-center rounded-2xl bg-acento px-6 text-lg font-semibold text-fondo hover:brightness-110"
          >
            Ingresar a mi sede
          </Link>
        </main>
      )}

      {acceso.tipo === 'autenticado' && (
        <>
          {acceso.eventos.length === 0 ? (
            <main className="mx-auto flex w-full max-w-md flex-col gap-3 px-4 py-8">
              <h1 className="font-titulo text-3xl text-texto">{acceso.sedeNombre}</h1>
              <p className="text-base text-texto-suave">Todavía no hay ningún evento abierto para reservar.</p>
            </main>
          ) : (() => {
            const eventoActivoId = eventoId ?? acceso.eventos[0].id;
            return (
              <>
                {acceso.eventos.length > 1 && (
                  <div className="mx-auto flex w-full max-w-md flex-wrap items-center gap-2 px-4 pt-4 lg:max-w-7xl">
                    <span className="text-sm font-semibold uppercase tracking-wider text-texto-suave">Evento:</span>
                    {acceso.eventos.map((ev) => (
                      <Boton
                        key={ev.id}
                        variante={ev.id === eventoActivoId ? 'primario' : 'secundario'}
                        aria-pressed={ev.id === eventoActivoId}
                        onClick={() => setEventoId(ev.id)}
                      >
                        {ev.nombre}
                      </Boton>
                    ))}
                  </div>
                )}
                <SedePanel
                  key={eventoActivoId}
                  eventoId={eventoActivoId}
                  onSesionExpirada={manejarSesionExpirada}
                />
              </>
            );
          })()}
        </>
      )}
    </>
  );
}
