# Imagen base con R, Shiny y Tidyverse (Ubuntu LTS + binarios de Posit Package Manager)
FROM rocker/shiny-verse:4.5

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PIP_NO_CACHE_DIR=1 \
    PYTHONDONTWRITEBYTECODE=1

# Dependencias del sistema para Python (reticulate), FactoMineR/factoextra, openxlsx y gráficos
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-venv \
    python3-pip \
    python3-dev \
    cmake \
    gfortran \
    libblas-dev \
    liblapack-dev \
    libnlopt-dev \
    libglpk-dev \
    libgmp-dev \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    zlib1g-dev \
    libcairo2-dev \
    libfontconfig1-dev \
    libfreetype6-dev \
    libfribidi-dev \
    libharfbuzz-dev \
    libjpeg-dev \
    libpng-dev \
    libtiff5-dev \
    zip \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Entorno virtual de Python para AIDA (usado por reticulate)
COPY requirements.txt /tmp/requirements.txt
RUN python3 -m venv /opt/aida-venv \
    && /opt/aida-venv/bin/pip install --upgrade pip \
    && /opt/aida-venv/bin/pip install -r /tmp/requirements.txt \
    && rm -f /tmp/requirements.txt

# Paquetes de R requeridos por DaFu 03 + AIDA (preinstalados como binarios desde PPM)
RUN install2.r --error --skipinstalled --ncpus -1 \
    jsonlite \
    reticulate \
    shiny \
    caret \
    FactoMineR \
    shinyWidgets \
    shinydashboard \
    xtable \
    openxlsx \
    factoextra \
    ggthemes \
    tvthemes \
    dplyr \
    tidyverse \
    DT \
    htmlwidgets

# Verificación en tiempo de build de que no falte ningún paquete de R
RUN Rscript -e "pkgs <- c('jsonlite','reticulate','shiny','caret','FactoMineR','shinyWidgets','shinydashboard','xtable','openxlsx','factoextra','ggthemes','tvthemes','dplyr','tidyverse','DT','htmlwidgets'); miss <- setdiff(pkgs, rownames(installed.packages())); if (length(miss)) stop('Faltan paquetes de R: ', paste(miss, collapse = ', '))"

WORKDIR /app

# Copiar AIDA
COPY cargar.R DESCRIPTION /app/
COPY R /app/R
COPY python /app/python
COPY kb /app/kb
COPY integracion /app/integracion

# Armar la copia integrada app03_AIDA sin modificar 03_AsociacionesDifusas
COPY 03_AsociacionesDifusas /app/app03_AIDA
RUN cp /app/integracion/app.R /app/app03_AIDA/app.R

# Variables de entorno internas (las claves como GEMINI_API_KEY se cargan como Secrets en Hugging Face Spaces)
ENV AIDA_HOME=/app \
    AIDA_PYTHON=/opt/aida-venv/bin/python \
    RETICULATE_PYTHON=/opt/aida-venv/bin/python \
    AIDA_PROVEEDOR=gemini \
    HOME=/home/aida \
    PORT=7860

# Hugging Face Spaces ejecuta el contenedor con UID 1000 (usuario no root)
RUN mkdir -p /home/aida \
    && chown -R 1000:1000 /home/aida /app

USER 1000

# Prueba rápida de integración R + AIDA + Python durante el build
RUN Rscript -e "source('/app/cargar.R'); reticulate::use_python(Sys.getenv('AIDA_PYTHON'), required = TRUE); reticulate::import('jinja2'); stopifnot(file.exists('/app/app03_AIDA/app.R'), file.exists('/app/app03_AIDA/imagenes/sigVtest.png')); cat('AIDA-DaFu build OK\n')"

EXPOSE 7860

CMD ["Rscript", "-e", "shiny::runApp('/app/app03_AIDA', host = '0.0.0.0', port = as.integer(Sys.getenv('PORT', '7860')))"]
