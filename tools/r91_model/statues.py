"""Static node meshes use node units, with the origin at the centre of the first air cell."""
from types import SimpleNamespace
import struct
import numpy as np
from gen_cloak_model import Chunk, check_source_winding, find_node, kid, parse
from rig import node


def surface(points, normals, uv, tris):
    return SimpleNamespace(points=np.asarray(points), normals=np.asarray(normals),
                           uv=np.asarray(uv), tris=np.asarray(tris))


def broken(model, parts):
    """Cut each solid against a sloping fracture. Seal every open section in fresh stone."""
    verts, norms, uvs, tris = [], [], [], []
    plane = np.array([-.10,1,.055])
    normal = plane / np.linalg.norm(plane)
    # Anchor the high lip to exactly half the original height while allowing
    # a diagonal fracture. Intersect all perch edges at the requested lip.
    half = .5*model.points[:,1].max()
    ends = model.points[model.tris]
    start,stop = ends.reshape(-1,3), np.roll(ends,-1,axis=1).reshape(-1,3)
    crosses = (start[:,1]<half) != (stop[:,1]<half)
    a,b = start[crosses],stop[crosses]
    lip = a + (b-a)*((half-a[:,1])/(b[:,1]-a[:,1]))[:,None]
    height = np.min(lip @ plane)
    def add(poly, cap=False):
        first = len(verts)
        for p,n,uv in poly:
            verts.append(p)
            norms.append(n)
            uvs.append(uv)
        for j in range(1,len(poly)-1):
            ids = [first,first+j,first+j+1]
            a,b,c = np.array(verts[-len(poly):])[[0,j,j+1]]
            if np.linalg.norm(np.cross(b-a,c-a)) < 1e-10:
                continue
            if cap and np.cross(b-a,c-a) @ normal < 0:
                ids.reverse()
            tris.append(ids)
    for part in parts:
        outline = {}
        for ids in model.tris[(model.tris[:,0]>=part.vertices.start)&(model.tris[:,0]<part.vertices.stop)]:
            poly = []
            for a,b in zip(ids,np.roll(ids,-1)):
                p,q = model.points[[a,b]]
                da,db = p@plane-height,q@plane-height
                if da<=0:
                    poly.append((p,model.normals[a],model.uv[a]))
                if (da<0) != (db<0):
                    t = da/(da-db)
                    cut = p+(q-p)*t
                    poly.append((cut,model.normals[a],model.uv[a]*(1-t)+model.uv[b]*t))
                    outline[tuple(cut.round(7))] = cut
            if len(poly)>=3:
                add(poly)
        if len(outline)>2:
            cut = np.array(list(outline.values()))
            center = cut.mean(axis=0)
            order = np.argsort(np.arctan2(cut[:,2]-center[2],cut[:,0]-center[0]))
            # A fan from an interior point also fills straight cut edges between facets.
            def fresh(p):
                return p,normal,[.30+.1*(p[0]-center[0]),.80+.1*(p[2]-center[2])]
            for a,b in zip(order,np.roll(order,-1)):
                add([fresh(center),fresh(cut[a]),fresh(cut[b])],True)
    result = surface(verts,norms,uvs,tris)
    assert np.isclose(result.points[:,1].max(),half)
    return result


def pack(stem, texture, model):
    verts = np.column_stack((model.points-[0,.5,0],model.normals,model.uv)).astype("<f4")
    mesh = Chunk("MESH",struct.pack("<i",0),[
        Chunk("VRTS",raw=struct.pack("<3i",1,1,2)+verts.tobytes()),
        Chunk("TRIS",raw=struct.pack("<i",0)+model.tris.astype("<i4").tobytes())])
    tex = Chunk("TEXS",raw=(texture+".png").encode()+b"\0"+struct.pack("<2i5f",1,2,0,0,1,1,0))
    brush = Chunk("BRUS",raw=struct.pack("<i",1)+b"Slate\0"+struct.pack("<5f3i",1,1,1,1,0,1,0,0))
    data = Chunk("BB3D",struct.pack("<i",1),[tex,brush,node(stem,(0,0,0),[mesh])]).encode()
    tree = parse(data,0,len(data))
    mesh = kid(find_node(tree,stem),"MESH")
    v,t = kid(mesh,"VRTS"),kid(mesh,"TRIS")
    check_source_winding(v,t)
    decoded = np.frombuffer(v.raw[12:],"<f4").reshape(-1,8)
    assert np.allclose(decoded[:,:3]+[0,.5,0],model.points,atol=1e-6)
    assert np.allclose(decoded[:,3:6],model.normals) and np.allclose(decoded[:,6:],model.uv)
    assert np.array_equal(np.frombuffer(t.raw[4:],"<i4").reshape(-1,3), model.tris)
    return data
