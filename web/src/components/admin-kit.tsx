import { useState } from "react"
import { Button } from "@/components/ui/button"
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { type Length, LENGTHS } from "@/lib/admin"

// The parts the admin pages share: a page's heading, the figures on the
// overview, tables, and the dialog every change goes through (a change to a
// player, a ban, a takedown or a revoked key is never one click).

export function AdminHeading({ title, children }: { title: string; children?: React.ReactNode }) {
  return (
    <div className="flex flex-wrap items-end justify-between gap-4">
      <h1 className="font-display text-4xl leading-none font-extrabold uppercase">{title}</h1>
      {children}
    </div>
  )
}

export function Stat({ label, value, hint }: { label: string; value: React.ReactNode; hint?: string }) {
  return (
    <div className="border-l border-border pl-4">
      <dt className="font-mono text-[11px] text-muted-foreground uppercase">{label}</dt>
      <dd className="mt-1 font-display text-3xl font-bold tabular-nums">{value}</dd>
      {hint && <dd className="mt-0.5 text-xs text-muted-foreground">{hint}</dd>}
    </div>
  )
}

export function Panel({
  title,
  children,
  action,
}: {
  title: string
  children: React.ReactNode
  action?: React.ReactNode
}) {
  return (
    <section className="mt-10">
      <div className="flex items-baseline justify-between gap-4 border-b border-border pb-2">
        <h2 className="text-xs font-bold tracking-[0.2em] text-primary uppercase">{title}</h2>
        {action}
      </div>
      <div className="mt-4">{children}</div>
    </section>
  )
}

export const Th = ({ children, right }: { children?: React.ReactNode; right?: boolean }) => (
  <th className={`py-2 pr-3 font-normal ${right ? "text-right" : ""}`}>
    {children ?? <span className="sr-only">Actions</span>}
  </th>
)
export const Td = ({ children, right, mono }: { children?: React.ReactNode; right?: boolean; mono?: boolean }) => (
  <td className={`py-2 pr-3 align-top ${right ? "text-right" : ""} ${mono ? "font-mono text-xs" : ""}`}>{children}</td>
)

export function AdminTable({ head, children }: { head: React.ReactNode; children: React.ReactNode }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-left text-sm">
        <thead className="font-mono text-xs text-muted-foreground uppercase">
          <tr className="border-b">{head}</tr>
        </thead>
        <tbody className="[&>tr]:border-b">{children}</tbody>
      </table>
    </div>
  )
}

export function Loading({ what, error, empty }: { what: string; error?: Error | null; empty?: boolean }) {
  if (error) return <p className="mt-6 text-destructive">{error.message}</p>
  if (empty) return <p className="mt-6 text-muted-foreground">No {what} yet.</p>
  return null
}

type ConfirmValues = { reason: string; length: Length }

/**
 * A button that opens a dialog saying what's about to happen, asks for a
 * reason (and how long) where the change takes one, and does it on Confirm.
 * A failure stays in the dialog to read.
 */
export function Confirm({
  label,
  title,
  description,
  confirm,
  destructive = false,
  reason,
  length,
  size = "sm",
  disabled = false,
  run,
}: {
  label: React.ReactNode
  title: string
  description: React.ReactNode
  confirm: string
  destructive?: boolean
  /** ask why: the placeholder; the player or host is shown it */
  reason?: string
  /** ask how long */
  length?: boolean
  size?: "sm" | "xs"
  disabled?: boolean
  run: (v: ConfirmValues) => Promise<unknown>
}) {
  const [open, setOpen] = useState(false)
  const [why, setWhy] = useState("")
  const [len, setLen] = useState<Length>(LENGTHS[1].value)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState("")
  return (
    <Dialog
      open={open}
      onOpenChange={(o) => {
        setOpen(o)
        if (o) {
          setWhy("")
          setError("")
        }
      }}
    >
      <DialogTrigger asChild>
        <Button size={size} variant={destructive ? "destructive" : "outline"} disabled={disabled}>
          {label}
        </Button>
      </DialogTrigger>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          <DialogDescription>{description}</DialogDescription>
        </DialogHeader>
        <form
          className="grid gap-4"
          onSubmit={(e) => {
            e.preventDefault()
            setBusy(true)
            setError("")
            run({ reason: why.trim(), length: len }).then(
              () => {
                setBusy(false)
                setOpen(false)
              },
              (err: Error) => {
                setBusy(false)
                setError(err.message)
              }
            )
          }}
        >
          {length && (
            <fieldset className="grid gap-2">
              <legend className="mb-2 text-xs font-medium">For how long</legend>
              <div className="flex flex-wrap gap-2">
                {LENGTHS.map((l) => (
                  <Button
                    key={l.label}
                    type="button"
                    size="sm"
                    variant={JSON.stringify(l.value) === JSON.stringify(len) ? "default" : "outline"}
                    aria-pressed={JSON.stringify(l.value) === JSON.stringify(len)}
                    onClick={() => setLen(l.value)}
                  >
                    {l.label}
                  </Button>
                ))}
              </div>
            </fieldset>
          )}
          {reason !== undefined && (
            <div className="grid gap-2">
              <Label htmlFor="admin-reason">Reason</Label>
              <Input
                id="admin-reason"
                value={why}
                maxLength={200}
                placeholder={reason}
                onChange={(e) => setWhy(e.target.value)}
              />
            </div>
          )}
          {error && (
            <p role="alert" className="text-sm text-destructive">
              {error}
            </p>
          )}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => setOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" variant={destructive ? "destructive" : "default"} disabled={busy}>
              {busy ? "Working…" : confirm}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
