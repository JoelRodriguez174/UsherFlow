// @vitest-environment jsdom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { cleanup, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

const replace = vi.fn();

vi.mock('next/navigation', () => ({
  useRouter: () => ({ replace, push: vi.fn() }),
}));

vi.mock('@/components/sede/SedePanel', () => ({
  SedePanel: ({ eventoId, onSesionExpirada }: { eventoId: string; onSesionExpirada?(): void }) => (
    <div data-testid="sede-panel">
      <span>{`panel:${eventoId}`}</span>
      <button type="button" onClick={() => onSesionExpirada?.()}>
        Simular expirada
      </button>
    </div>
  ),
}));

import { SedePagina } from './SedePagina';

function jsonRes(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status });
}

beforeEach(() => {
  replace.mockReset();
});

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('SedePagina', () => {
  it('muestra acceso cuando /api/sede/sesion responde 401 o autenticado:false', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(jsonRes({ autenticado: false }, 401)));
    render(<SedePagina />);
    expect(await screen.findByRole('heading', { name: 'Ingresá con tu cuenta de sede' })).toBeTruthy();
    expect(screen.getByRole('link', { name: 'Ingresar a mi sede' }).getAttribute('href')).toBe('/');
  });

  it('distingue error de red/500 de sin_sesion y permite reintentar', async () => {
    const user = userEvent.setup();
    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(new Response('Error interno', { status: 500 }))
      .mockResolvedValueOnce(
        jsonRes({
          autenticado: true,
          sede: { nombre: 'Moreno' },
          eventos: [{ id: 'ev-1', nombre: 'Conferencia', fecha_limite: null, abierto: true }],
        }),
      );
    vi.stubGlobal('fetch', fetchMock);

    render(<SedePagina />);
    expect((await screen.findByRole('alert')).textContent).toMatch(/No pudimos comprobar tu sesión/);
    await user.click(screen.getByRole('button', { name: 'Probar de nuevo' }));
    expect(await screen.findByText('panel:ev-1')).toBeTruthy();
  });

  it('muestra mensaje vacío cuando el pastor no tiene eventos abiertos', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(jsonRes({ autenticado: true, sede: { nombre: 'Catán' }, eventos: [] })),
    );
    render(<SedePagina />);
    expect(await screen.findByRole('heading', { name: 'Catán' })).toBeTruthy();
    expect(screen.getByText(/Todavía no hay ningún evento abierto/)).toBeTruthy();
  });

  it('permite cambiar entre múltiples eventos, cerrar sesión y redirigir ante sesión expirada', async () => {
    const user = userEvent.setup();
    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(
        jsonRes({
          autenticado: true,
          sede: { nombre: 'Moreno' },
          eventos: [
            { id: 'ev-1', nombre: 'Conferencia A', fecha_limite: null, abierto: true },
            { id: 'ev-2', nombre: 'Conferencia B', fecha_limite: null, abierto: true },
          ],
        }),
      )
      .mockResolvedValueOnce(jsonRes({ ok: true }));
    vi.stubGlobal('fetch', fetchMock);

    render(<SedePagina />);
    expect(await screen.findByText('panel:ev-1')).toBeTruthy();

    await user.click(screen.getByRole('button', { name: 'Conferencia B' }));
    expect(screen.getByText('panel:ev-2')).toBeTruthy();

    await user.click(screen.getByRole('button', { name: 'Simular expirada' }));
    expect(replace).toHaveBeenCalledWith('/');

    await user.click(screen.getByRole('button', { name: 'Cerrar sesión' }));
    await waitFor(() => expect(fetchMock).toHaveBeenCalledWith('/api/sede/auth/salir', { method: 'POST' }));
    expect(replace).toHaveBeenCalledTimes(2);
  });
});
