import type { ArmazemInterface } from "./armazem.interface";

const LOJA = "kv";

/** IndexedDB é o único lugar que guarda `CryptoKey` não exportável (structured clone). */
export class ArmazemIndexedDb implements ArmazemInterface {
  private abertura?: Promise<IDBDatabase>;
  constructor(private readonly nome = "cofre-extensao") {}

  private abrir(): Promise<IDBDatabase> {
    this.abertura ??= new Promise((resolve, reject) => {
      const r = indexedDB.open(this.nome, 1);
      r.onupgradeneeded = () => r.result.createObjectStore(LOJA);
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(new Error("armazem"));
    });
    return this.abertura;
  }

  private async operar<T>(modo: IDBTransactionMode, f: (l: IDBObjectStore) => IDBRequest<T>): Promise<T> {
    const db = await this.abrir();
    return new Promise((resolve, reject) => {
      const req = f(db.transaction(LOJA, modo).objectStore(LOJA));
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(new Error("armazem"));
    });
  }

  ler<T>(chave: string) {
    return this.operar<T | undefined>("readonly", (l) => l.get(chave));
  }
  async gravar(chave: string, valor: unknown) {
    await this.operar("readwrite", (l) => l.put(valor, chave));
  }
  async apagar(chave: string) {
    await this.operar("readwrite", (l) => l.delete(chave));
  }
}
