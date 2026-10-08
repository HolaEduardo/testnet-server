import {
  Controller,
  Post,
  Body,
  Headers,
  BadRequestException,
} from '@nestjs/common';
import { DeploymentService } from '../services/deployService/deployment.service';
import { DeployContractService } from '../services/deployService/deploy-contract.service';
import { endPoints } from '../config/config';
import { WalletService } from '../services/walletServices/wallet.service';
import { type Hex } from 'viem';

const base = endPoints;

@Controller(base.deployments.base)
export class DeployController {
  constructor(
    private readonly deploymentService: DeploymentService,
    private readonly deployContractService: DeployContractService,
    private readonly walletService: WalletService,
  ) {}

  /**
   * POST /deploy/deploy-contract
   * Despliegue directo vía EOA (sin multifirma).
   * Body: { contractName: string, args: any[] }
   */
  @Post('/deploy-contract')
  async deployContract(
    @Headers('authorization') authHeader: string,
    @Body('contractName') contractName: string,
    @Body('args') args: any[],
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    if (!contractName) throw new BadRequestException('contractName is required');

    const wallet = await this.walletService.userConnectWithEoa(authHeader);
    return await this.deployContractService.deployWithEoa(wallet, contractName, args ?? []);
  }

  /**
   * POST /deploy/deploy-through-lineal-deployer
   * Despliega un contrato a través del LinealDeployer (multifirma SmartAccount).
   * Body: {
   *   linealDeployerAddress: string,   // 0x... contrato LinealDeployer ya en chain
   *   contractName: string,            // ej. "LinealInstitution"
   *   args: any[],                     // args del constructor del contrato destino
   *   saltSeed?: string,               // semilla para el salt CREATE2
   * }
   */
  @Post('/deploy-through-lineal-deployer')
  async deployThroughLinealDeployer(
    @Headers('authorization') authHeader: string,
    @Body('linealDeployerAddress') linealDeployerAddress: string,
    @Body('contractName') contractName: string,
    @Body('args') args: any[],
    @Body('saltSeed') saltSeed?: string,
  ) {
    if (!authHeader) throw new BadRequestException('Authorization Bearer token is required');
    if (!linealDeployerAddress) throw new BadRequestException('linealDeployerAddress is required');
    if (!contractName) throw new BadRequestException('contractName is required');

    const wallet = await this.walletService.userConnectWithToken(authHeader);
    return await this.deployContractService.deployThroughLinealDeployer(
      wallet,
      linealDeployerAddress as Hex,
      contractName,
      args ?? [],
      saltSeed ?? '',
    );
  }
}
