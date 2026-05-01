import { encodeDeployData, getContractAddress, keccak256, toHex } from 'viem';
import { ContractInterface } from '../../interfaces/contract.interfaces';
import { Injectable } from '@nestjs/common';
// NO TOCAR, ES ESTANDAR DE DESARROLLO, USAR COMO GUÍA.
@Injectable()
class DeployService {
  private _calculateCreate2Address(
    deployFactoryAddress: `0x${string}`,
    bytecode: `0x${string}`,
    salt: `0x${string}`,
  ): `0x${string}` {
    return getContractAddress({
      from: deployFactoryAddress,
      bytecode,
      opcode: 'CREATE2',
      salt,
    });
  }

  private _generateSalt(contractName: string): `0x${string}` {
    return keccak256(toHex(contractName));
  }

  public encodeContract({
    artifact,
    args,
    nameContract,
    deployFactoryAddress,
  }): ContractInterface {
    const bytecode = encodeDeployData({
      abi: artifact.abi,
      bytecode: artifact.bytecode as `0x${string}`,
      args: args,
    });
    const salt = this._generateSalt(nameContract);
    const address = this._calculateCreate2Address(
      deployFactoryAddress,
      bytecode,
      salt,
    );
    return { name: nameContract, bytecode, salt, address };
  }

  public getDeployContract(artifact: any, args: any[]) {
    const data = encodeDeployData({
      abi: artifact.abi,
      bytecode: artifact.bytecode as `0x${string}`,
      args: args,
    });
    return { 
      to: null, 
      data, 
      abi: artifact.abi,
      functionName: 'constructor', // Se mantiene para compatibilidad con interfaces
      args: args
    };
  }
}

export default DeployService;
