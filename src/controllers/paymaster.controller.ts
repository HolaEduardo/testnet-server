import { Body, Controller, Headers, HttpException, Post } from '@nestjs/common';
import { timingSafeEqual } from 'crypto';
import { PaymasterService } from '../services/walletServices/paymaster.service';

@Controller('paymaster')
export class PaymasterController {
  constructor(private readonly service: PaymasterService) {}

  @Post()
  async handle(
    @Headers('x-paymaster-key') key: string | undefined,
    @Body() body: { id: number | string; method: string; params: any[] },
  ) {
    this.assertAuthorized(key);

    try {
      const [userOp, entryPoint, chainIdHex] = body.params ?? [];

      if (String(entryPoint).toLowerCase() !== String(process.env.ENTRYPOINT_ADDRESS).toLowerCase()) {
        throw new Error('EntryPoint no soportado');
      }
      if (Number(BigInt(chainIdHex)) !== Number(process.env.CHAIN_ID)) {
        throw new Error('Cadena no soportada');
      }

      let result: unknown;
      switch (body.method) {
        case 'pm_getPaymasterStubData':
          result = await this.service.getStubData(userOp);
          break;
        case 'pm_getPaymasterData':
          result = await this.service.getData(userOp);
          break;
        default:
          return { jsonrpc: '2.0', id: body.id, error: { code: -32601, message: 'Method not found' } };
      }
      return { jsonrpc: '2.0', id: body.id, result };
    } catch (e) {
      return { jsonrpc: '2.0', id: body.id, error: { code: -32000, message: (e as Error).message } };
    }
  }

  private assertAuthorized(key: string | undefined) {
    const expected = process.env.PAYMASTER_API_KEY;
    if (!expected || !key) throw new HttpException('unauthorized', 401);
    const a = Buffer.from(key);
    const b = Buffer.from(expected);
    if (a.length !== b.length || !timingSafeEqual(a, b)) throw new HttpException('unauthorized', 401);
  }
}