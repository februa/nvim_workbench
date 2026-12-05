import type { Item } from "@shougo/ddu-vim/types";
import { BaseSource } from "@shougo/ddu-vim/source";

type ActionData = {
  bufNr: number;
  path: string;
  lineNr: number;
  col: number;
  text: string;
};
type Params = { items: Item<ActionData>[] };

export class Source extends BaseSource<Params> {
  override kind = "file";

  override gather(args: { sourceParams: Params }): ReadableStream<Item<ActionData>[]> {
    return new ReadableStream({
      start(controller) {
        controller.enqueue(args.sourceParams.items);
        controller.close();
      },
    });
  }

  override params(): Params {
    return { items: [] };
  }
}
