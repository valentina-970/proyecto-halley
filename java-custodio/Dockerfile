FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src/ src/
RUN mvn -B -q package dependency:copy-dependencies

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app/java
COPY --from=build /src/target/classes classes/
COPY --from=build /src/target/dependency lib/
CMD ["java", "-cp", "classes:lib/*", "com.halley7.Servidor"]
