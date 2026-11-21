import { Icon } from './Icon'

// A file field in the cabinet's own look and language. The browser's own control is always drawn in the
// language of the browser ("Выберите файл" in an English cabinet) and looks like nothing else on the page;
// here the real input is kept for the keyboard and screen readers, and a button with the file name is shown.
const TEXT = { en: { choose: 'Choose a file', other: 'Choose another', none: 'No file chosen' }, ru: { choose: 'Выбрать файл', other: 'Выбрать другой', none: 'Файл не выбран' } } as const

export function FilePick({ id, file, onPick, accept, lang, disabled }: {
  id?: string; file: File | null; onPick: (f: File | null) => void; accept?: string; lang: 'en' | 'ru'; disabled?: boolean
}) {
  const x = TEXT[lang]
  return (
    <span data-file-pick className="flex min-w-0 flex-wrap items-center gap-x-3 gap-y-1.5">
      <label className={`inline-flex h-9 shrink-0 items-center gap-2 rounded-lg bg-sheet px-3 text-t3 font-medium shadow-[inset_0_0_0_1px_var(--color-line2)] focus-within:outline-2 focus-within:outline-offset-2 focus-within:outline-go ${disabled ? 'opacity-50' : 'cursor-pointer hover:bg-hover'}`}>
        <Icon name="upload" />{file ? x.other : x.choose}
        <input id={id} type="file" accept={accept} disabled={disabled} className="sr-only" onChange={(e) => { onPick(e.target.files?.[0] ?? null); e.target.value = '' }} />
      </label>
      <span className={`min-w-0 truncate text-t2 ${file ? 'text-ink' : 'text-muted'}`}>{file ? file.name : x.none}</span>
    </span>
  )
}
