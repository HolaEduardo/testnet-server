import { Injectable, Logger } from '@nestjs/common';
import ArtifactsService from '../artifactServices/artifacts.service';
import { type Abi, type Hex } from 'viem';
import { keccak256, toHex } from 'viem';
import { SignerService } from "../signingServices/signer.service";
import { MintProfileDto, UpdateScoreDto, AddDimensionDto } from '../../types/identity.types';
import {ConnectedWallet} from "../../interfaces/wallet.interface";

@Injectable()
export class IdentityService {
  private readonly logger = new Logger(IdentityService.name);

  constructor(
    private readonly signerService: SignerService,
    private readonly artifactsService: ArtifactsService,
  ) { }

  /**
   * Recolecta los parámetros y prepara el 'User Intent' para mintear
   * un perfil NFT de reputación a un usuario.
   */
  async mintProfile(
      wallet: ConnectedWallet,
    identityContractAddress: Hex,
    username: string,
    address: string
  ): Promise<any> {
    this.logger.log(`👤 Preparando minteo de perfil QREP para ${address}`);

    const identityArtifact = await this.artifactsService.getArtifactByName('LinealIdentity');
    const calls = {
          to: identityContractAddress,
          abi: identityArtifact.abi as Abi,
          functionName: 'mintProfile',
          args: [
            address,
            username
          ],
          value: 0n,
        };
    return this.signerService.executeUserOp(wallet, { 
      calls: [calls], 
      operationName: 'mintProfile' 
    });
  }
  /**
   * Recolecta los parámetros del usuario para actualizar la puntuación (Reputación)
   * Ejemplo: "Quiero sumarle 10 puntos de 'contribution' a este usuario".
   */
  async updateScore(
    wallet: ConnectedWallet,
    identityContractAddress: Hex,
    dto: any,
    address: string,
    dimensionMame: string
  ) {

    const identityArtifact = await this.artifactsService.getArtifactByName('LinealIdentity');
    const dimensionId = keccak256(toHex(dimensionMame));

    const callData = {
      to: identityContractAddress,
      abi: identityArtifact.abi as Abi,
      functionName: 'updateScore',
      args: [
        BigInt(dto.targetTokenId),
        dimensionId,
        BigInt(dto.delta),
        dto.positive
      ],
      value: 0n,
    };

    return this.signerService.executeUserOp(wallet, {
      calls: [callData],
      operationName: `Actualizar Score de Reputación (${dimensionMame})`,
    });
  }

  /**
   * Recolecta los parámetros del dominio para agregar una nueva dimensión de evaluación.
   * Ejemplo: "Crear dimensión de 'honestidad'".
   */
  async addDimension(
    wallet: ConnectedWallet,
    identityContractAddress: Hex,
    dto: AddDimensionDto
  ): Promise<any> {
    this.logger.log(`📏 Preparando creación de dimensión de reputación: ${dto.dimensionName}`);

    const identityArtifact = await this.artifactsService.getArtifactByName('LinealIdentity');
    const dimensionId = keccak256(toHex(dto.dimensionName));

    const callData = {
      to: identityContractAddress,
      abi: identityArtifact.abi as Abi,
      functionName: 'addDimension',
      args: [
        dimensionId,
        dto.dimensionName
      ],
      value: 0n,
    };

    return this.signerService.executeUserOp(wallet, {
      calls: [callData],
      operationName: `Agregar Dimensión de Reputación`,
    });
  }
}
