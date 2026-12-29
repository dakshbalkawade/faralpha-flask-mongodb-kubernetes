// The official MongoDB image runs this script only when /data/db is empty.
// The root user is created by the image before initialization scripts execute.
const appUsername = process.env.MONGO_APP_USERNAME;
const appPassword = process.env.MONGO_APP_PASSWORD;
const databaseName = process.env.MONGO_INITDB_DATABASE || "flask_db";

if (!appUsername || !appPassword) {
  throw new Error("MONGO_APP_USERNAME and MONGO_APP_PASSWORD must be set");
}

const applicationDatabase = db.getSiblingDB(databaseName);
if (!applicationDatabase.getUser(appUsername)) {
  applicationDatabase.createUser({
    user: appUsername,
    pwd: appPassword,
    roles: [{ role: "readWrite", db: databaseName }]
  });
  print("Created least-privilege application user for " + databaseName);
}
