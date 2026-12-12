'use client';

import { useRef, useState, type KeyboardEvent } from 'react';
import { gameplay, stillPath } from '@/lib/press-kit';

/** A manual gallery. The browser's modal dialog keeps focus inside and returns it on Escape. */
export default function GameGallery() {
  const [index, setIndex] = useState(0);
  const dialog = useRef<HTMLDialogElement>(null);
  const item = gameplay[index];
  const count = gameplay.length;
  const step = (delta: number) => setIndex((current) => (current + count + delta) % count);

  /** Restrict the arrow shortcuts to the focused gallery or its enlarged view. */
  const onKey = (event: KeyboardEvent) => {
    if (event.metaKey || event.altKey || event.ctrlKey || event.shiftKey) return;
    if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
      event.preventDefault();
      step(event.key === 'ArrowRight' ? 1 : -1);
    }
  };

  const control = 'inline-flex h-11 min-w-11 cursor-pointer items-center justify-center rounded-control border border-line-strong text-text hover-always:border-signal hover-always:text-signal';
  const controls = (
    <div className="flex flex-wrap items-center gap-2">
      <p aria-live="polite" aria-atomic="true" className="mr-auto flex flex-[1_1_8rem] flex-wrap items-baseline gap-x-3 text-sm">
        <span className="font-mono text-signal">{index + 1} / {count}</span>
        <span className="font-heading font-semibold">{item.title}</span>
      </p>
      {([-1, 1] as const).map((offset) => (
        <button type="button" key={offset} aria-label={offset < 0 ? 'Previous screenshot' : 'Next screenshot'}
          className={control} onClick={() => step(offset)}>
          <svg width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
            <path transform={offset < 0 ? 'rotate(180 12 12)' : undefined} d="M3 12H21M13 4L21 12L13 20" />
          </svg>
        </button>
      ))}
    </div>
  );

  return (
    <div role="group" aria-label="Gameplay screenshots" className="min-w-0" onKeyDown={onKey}>
      <button type="button" className="group relative block w-full cursor-zoom-in overflow-hidden rounded-card ring-1 ring-white/15"
        aria-label={`Enlarge screenshot, ${item.title}`} aria-haspopup="dialog" onClick={() => dialog.current?.showModal()}>
        <img src={stillPath(item.file)} alt={item.alt} width={1920} height={1080} className="h-auto w-full" loading="lazy" decoding="async" />
        <span className="absolute right-3 bottom-3 flex size-10 items-center justify-center rounded-control border border-white/30 bg-ink/80 group-hover:text-signal">
          <svg aria-hidden="true" viewBox="0 0 24 24" width="20" height="20" stroke="currentColor" strokeWidth="2" fill="none">
            <path d="M3 9V3H9M15 3H21V9M21 15V21H15M9 21H3V15" />
          </svg>
        </span>
      </button>
      <div className="my-4 grid grid-cols-4 gap-3 phone:gap-2">
        {gameplay.map(({ file, title }, i) => (
          <button key={file} type="button" className="min-h-11 cursor-pointer rounded-sm opacity-65 ring-1 ring-white/25 hover-always:opacity-100 aria-pressed:opacity-100 aria-pressed:ring-2 aria-pressed:ring-signal"
            aria-label={`Show ${title.toLowerCase()}`} aria-pressed={i === index} onClick={() => setIndex(i)}>
            <img src={stillPath(file)} loading="lazy" decoding="async" width={1920} height={1080} alt="" className="h-full w-full rounded-sm object-cover" />
          </button>
        ))}
      </div>
      {controls}
      <dialog ref={dialog} aria-label="Enlarged gameplay screenshot"
        className="fixed inset-0 m-auto max-h-[100dvh] w-[min(96vw,1600px)] max-w-none rounded-card bg-ink p-3 text-text backdrop:bg-black/90 [html:has(&[open])]:overflow-hidden">
        <div className="mb-3 flex flex-wrap items-center justify-between gap-3">
          <span className="font-heading text-sm">In-game screenshots</span>
          <button type="button" className={`${control} px-4`} onClick={() => dialog.current?.close()}>Close</button>
        </div>
        <img src={stillPath(item.file)} width={1920} height={1080} alt={item.alt} className="mx-auto mb-3 max-h-[calc(100dvh-10rem)] w-full object-contain" loading="lazy" />
        {controls}
      </dialog>
    </div>
  );
}
