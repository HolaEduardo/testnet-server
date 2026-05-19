const axios = require('axios');

/**
 * Lógica para un nodo de n8n (Tipo Code) que actúa como buscador DuckDuckGo.
 * Diseñado para ser el primer paso del hilo lógico del Estratega.
 */
async function searchDuckDuckGo(query) {
    try {
        // DuckDuckGo Instant Answer API
        // Nota: Para búsquedas de noticias completas, se recomienda usar un scraper o un API de terceros.
        // Aquí usamos la API oficial para respuestas rápidas.
        const url = `https://api.duckduckgo.com/?q=${encodeURIComponent(query)}&format=json&no_html=1&skip_disambig=1`;

        const response = await axios.get(url, {
            headers: {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36'
            }
        });

        const data = response.data;
        console.log(data);

        // Estructuramos el resultado para que el Planificador de Misiones lo entienda
        return {
            query: query,
            abstract: data.AbstractText || "No se encontró un resumen directo.",
            source: data.AbstractSource || "DuckDuckGo",
            related_topics: data.RelatedTopics ? data.RelatedTopics.slice(0, 3).map(topic => topic.Text) : [],
            external_url: data.AbstractURL || ""
        };
    } catch (error) {
        console.error('Error en búsqueda DuckDuckGo:', error.message);
        return {
            query: query,
            error: "No se pudo completar la búsqueda externa.",
            details: error.message
        };
    }
}

// Ejemplo de uso para n8n (Nodo Code)
// El 'input' vendría de la instrucción generada por el Planner

const query = "Linear Protocol latest news";

return searchDuckDuckGo(query).then(result => {
    return [{ json: result }];
});
