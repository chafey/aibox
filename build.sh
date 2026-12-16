cd basalt
cmake --preset release -DCMAKE_CXX_FLAGS_RELEASE="-O3 -march=znver5 -DNDEBUG" -DCMAKE_C_FLAGS_RELEASE="-O3 -march=znver5 -DNDEBUG" -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON 
cmake --build --preset release
