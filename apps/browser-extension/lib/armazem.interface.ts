/** Armazém chave-valor que guarda objetos estruturados (inclui `CryptoKey` não exportável). */
export interface ArmazemInterface {
  ler<T>(chave: string): Promise<T | undefined>;
  gravar(chave: string, valor: unknown): Promise<void>;
  apagar(chave: string): Promise<void>;
}
