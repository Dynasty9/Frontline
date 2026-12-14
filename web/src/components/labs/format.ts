// What the Labs page's sections share: the easing, and how numbers read.

export const EASE = [0.22, 1, 0.36, 1] as const

export const pct = (x: number) => `${Math.round(x * 100)}%`

/** "5-minute", for a battle's length in seconds */
export const minutes = (s?: number) => (s ? `${Math.round(s / 60)}-minute` : "short")
