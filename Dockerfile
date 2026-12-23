# Zewail Nexus in one container: Node builds the SPA, the .NET SDK publishes the API,
# and the ASP.NET runtime serves both from the same origin.
FROM node:22-alpine AS client
WORKDIR /src
COPY client/ ./client/
RUN cd client && npm ci && npm run build

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY api/ ./api/
COPY --from=client /src/api/ZewailNexus.API/wwwroot ./api/ZewailNexus.API/wwwroot
RUN dotnet publish api/ZewailNexus.API/ZewailNexus.API.csproj -c Release -o /app

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
COPY --from=build /app ./
ENV ASPNETCORE_ENVIRONMENT=Production \
    ASPNETCORE_FORWARDEDHEADERS_ENABLED=true \
    DOTNET_gcServer=0 \
    DOTNET_NOLOGO=1
EXPOSE 8080
# The platform injects PORT; the app must listen on it.
ENTRYPOINT ["sh", "-c", "ASPNETCORE_URLS=http://+:${PORT:-8080} exec dotnet ZewailNexus.API.dll"]
