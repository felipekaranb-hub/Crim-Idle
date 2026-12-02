interface Props {
  title: string
  milestone: string
  description: string
}

/** Tela provisória até o marco do roadmap que implementa a aba. */
export function Placeholder({ title, milestone, description }: Props) {
  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <h1 className="text-xl font-black">{title}</h1>
      <div className="rounded-xl border border-dashed border-muro bg-concreto p-4 text-sm text-zinc-400">
        <p className="mb-1 font-semibold text-zinc-300">Chega no {milestone}</p>
        <p>{description}</p>
      </div>
    </section>
  )
}
