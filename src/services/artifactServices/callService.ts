import {Injectable, Logger} from '@nestjs/common';

/**
 * @service ReputationArtifactsService
 * @notice Servicio de artifacts dedicado exclusivamente al contrato ReputationNFT.
 * Está separado del ArtifactsService principal para no afectar el despliegue
 * del stack core cuando ReputationNFT aún no está compilado.
 */
@Injectable()
export class CallsService {
  private readonly logger = new Logger(CallsService.name);

  public getCalls(toAddress, abi, functionName, args): any[] {
    this.logger.log(`CallsService - getCalls: factoryAddress=${toAddress}, functionName=${functionName}`);
    this.logger.debug(`CallsService - getCalls: abi=${JSON.stringify(abi)}, functionArgs=${JSON.stringify(args)}`);
    return [
      {
        to: toAddress,
        abi: abi,
        functionName: functionName,
        args: args
      }
    ]
  }
}
