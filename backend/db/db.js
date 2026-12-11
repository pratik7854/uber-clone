const mongoose = require('mongoose');

function ConnectToDb() {
    const dbUri = process.env.DB_Connect;

    if (!dbUri) {
        console.error('ERROR: DB_Connect environment variable is not defined');
        process.exit(1);
    }

    // Connection options for production
    const options = {
        maxPoolSize: 10,
        serverSelectionTimeoutMS: 5000,
        socketTimeoutMS: 45000,
    };

    mongoose.connect(dbUri, options)
        .then(() => {
            console.log('✓ Connected to MongoDB Atlas');
            console.log('  Database:', mongoose.connection.name);
            console.log('  Host:', mongoose.connection.host);
        })
        .catch(err => {
            console.error('✗ MongoDB connection error:', err.message);
            process.exit(1);
        });

    // Handle connection events
    mongoose.connection.on('disconnected', () => {
        console.warn('MongoDB disconnected. Attempting to reconnect...');
    });

    mongoose.connection.on('reconnected', () => {
        console.log('MongoDB reconnected successfully');
    });

    mongoose.connection.on('error', (err) => {
        console.error('MongoDB error:', err.message);
    });
}

module.exports = ConnectToDb;