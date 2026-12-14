export const SQUAD_QUOTAS = { GK: 2, DEF: 5, MID: 5, FWD: 3 } as const;
export const STARTING_FORMATIONS = ['3-4-3','3-5-2','4-3-3','4-4-2','4-5-1','5-3-2','5-4-1'] as const;
export const STARTING_BUDGET = 100;
export const MAX_PER_CLUB = 3;
export type Position = keyof typeof SQUAD_QUOTAS;
