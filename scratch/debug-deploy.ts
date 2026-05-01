import { createPublicClient, http, type Hex } from 'viem';
import { baseSepolia } from 'viem/chains';

async function debugDeployment() {
    // La transacción que tú ya confirmaste como exitosa
    const txHash = '0x589810381e0aca2788f41270ad5c906e08aad8ebae7b997e103661d2eaebe9ab' as Hex;
    
    const client = createPublicClient({
        chain: baseSepolia,
        transport: http('https://sepolia.base.org')
    });

    console.log(`🔎 Analizando recibo de la transacción: ${txHash}...`);

    try {
        const receipt = await client.waitForTransactionReceipt({ hash: txHash });
        console.log(`✅ Transacción confirmada en bloque: ${receipt.blockNumber}`);
        console.log(`📍 Remitente (Smart Account): ${receipt.from}`);
        console.log(`🎯 Receptor (To): ${receipt.to}`);
        console.log(`📊 Status: ${receipt.status}`);

        // Verificamos si se creó un contrato directamente (to: null en la tx original)
        if (receipt.contractAddress) {
            console.log(`🚀 ¡CONTRATO DETECTADO! Dirección: ${receipt.contractAddress}`);
        }

        // Si no se creó directamente, buscamos en los logs (despliegue vía factoría)
        if (receipt.logs && receipt.logs.length > 0) {
            console.log(`\n📝 Analizando ${receipt.logs.length} logs para encontrar la dirección de despliegue...`);
            receipt.logs.forEach((log, index) => {
                // El evento de despliegue suele emitir la dirección en el log
                console.log(`Log ${index} Topics:`, log.topics);
            });
        }
        
    } catch (e) {
        console.error('❌ Error obteniendo el recibo:', e);
    }
}

debugDeployment();
