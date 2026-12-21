import type { Request, Response, NextFunction } from 'express';
export const errorHandler = (err: any, _req: Request, res: Response, _next: NextFunction) => {
  console.error(err);
  if (err.name === 'ZodError') return res.status(400).json({ error: err.errors });
  res.status(err.status || 500).json({ error: err.message || 'Internal error' });
};
