import type { Snippet, Changes } from "./model.js";
export interface Repository {
  list(): Promise<Snippet[]>;
  get(id: string): Promise<Snippet | undefined>;
  create(item: Snippet): Promise<void>;
  update(id: string, patch: Changes): Promise<Snippet | undefined>;
  delete(id: string): Promise<boolean>;
  health(): Promise<void>;
  close(): Promise<void>;
}
export class Unavailable extends Error {}
