# =========================
# 1. Builder Stage
# =========================
# FROM rocker/rstudio:4.5.1 AS builder
FROM rocker/rstudio:4.5.1

# software versions for project dependencies 
ENV PY_VERSION='3.12'
ENV RENV_VER='1.1.4'
ENV QUARTO_VERSION='1.7.32'
ARG QUARTO_ARCH='x86_64'

# ------------------------------------------------------
# Install build dependencies (only in builder)
# ------------------------------------------------------
RUN apt-get -qq update && export DEBIAN_FRONTEND=noninteractive \
 && apt-get -qq -y install --no-install-recommends \
    build-essential gfortran pkg-config \
    zlib1g-dev libbz2-dev liblzma-dev libssl-dev libffi-dev \
    libncurses5-dev libreadline-dev libnss3-dev libgdbm-dev \
    wget curl ca-certificates git unzip python3-dev python3-venv \
    libcurl4-openssl-dev libxml2-dev \
    libfontconfig1-dev libfreetype6-dev libglpk-dev \
    libicu-dev libpng-dev libx11-dev libxml2-dev libjpeg-dev \
    libharfbuzz-dev libfribidi-dev libtiff5-dev \
    libgsl-dev libgit2-dev


# ------------------------------------------------------
# Install Python (used in build only)
# ------------------------------------------------------
# RUN apt-get -y install --no-install-recommends \
#     software-properties-common && \
#     add-apt-repository ppa:deadsnakes/ppa && \
#     apt-get -y install python${PY_VERSION} python${PY_VERSION}-venv
# RUN cd /usr/bin && ln -sf python${PY_VERSION} python3


# ------------------------------------------------------
# Install Quarto (used in build only)
# ------------------------------------------------------
RUN wget --quiet -O quarto.deb \
      https://github.com/quarto-dev/quarto-cli/releases/download/v${QUARTO_VERSION}/quarto-${QUARTO_VERSION}-linux-${QUARTO_ARCH}.deb \
      && dpkg -i quarto.deb && rm quarto.deb

# ------------------------------------------------------
# Install ImageMagick
# ------------------------------------------------------
RUN git clone \
    --depth 1 \
    --branch 7.1.2-12 \
    https://github.com/ImageMagick/ImageMagick.git ImageMagick-7.1.2 && \
    cd ImageMagick-7.1.2 && \
    ./configure && \
    make && \
    make install

RUN echo "/usr/local/lib" > /etc/ld.so.conf.d/imagemagick.conf \
 && ldconfig
ENV PKG_CONFIG_PATH="/usr/local/lib/pkgconfig:$PKG_CONFIG_PATH"

# ------------------------------------------------------
# Install HDF5 prebuilt binary (Ubuntu 24.04)
# ------------------------------------------------------
RUN wget --quiet https://github.com/HDFGroup/hdf5/releases/download/hdf5_1.14.6/hdf5-1.14.6-ubuntu-2404_gcc.deb \
    && dpkg -i hdf5-1.14.6-ubuntu-2404_gcc.deb || apt-get -f install -y \
    && rm hdf5-1.14.6-ubuntu-2404_gcc.deb

# Configure library paths
RUN echo "/HDF_Group/HDF5/1.14.6/lib" > /etc/ld.so.conf.d/hdf5.conf && \
    ldconfig

# Environment for compilers and R packages
ENV HDF5_DIR="/HDF_Group/HDF5/1.14.6"
ENV PATH="$HDF5_DIR/bin:$PATH"
ENV LD_LIBRARY_PATH="$HDF5_DIR/lib:$LD_LIBRARY_PATH"
ENV PKG_CONFIG_PATH="$HDF5_DIR/lib/pkgconfig:$PKG_CONFIG_PATH"
ENV CPATH="$HDF5_DIR/include:$CPATH"
ENV LIBRARY_PATH="$HDF5_DIR/lib:$LIBRARY_PATH"

# Optional verification
RUN h5dump --version \
 && magick -version 

# ------------------------------------------------------
# Install R dependencies
# ------------------------------------------------------
RUN Rscript -e "install.packages('remotes', repos='https://cloud.r-project.org'); \
                remotes::install_version('renv', version = '$RENV_VER')"
RUN Rscript -e "install.packages('magick', repos='https://cloud.r-project.org'); \
                install.packages('rhdf5', repos='https://cloud.r-project.org')"

WORKDIR /home/rstudio
RUN bash /rocker_scripts/init_userconf.sh

# Copy project metadata
COPY renv.lock renv.lock
COPY .Rprofile .Rprofile
COPY renv/activate.R renv/activate.R
COPY renv/settings.json renv/settings.json

# Restore R environment (compile here)
RUN R --vanilla -e "renv::restore()"

# set the RENV cache path 
ENV RENV_CONFIG_CACHE_SYMLINKS=FALSE
ENV RENV_CONFIG_SANDBOX_ENABLED=FALSE
# ENV RENV_PATHS_CACHE=${RENV_PATHS_CACHE}


