-- Coordinates are partitioned by routing bucket and 32 m cells. Only the
-- nearest limit entries are retained, even if a gallery fills a single cell.
function PolaroidSpatialIndex()
    local cells,keys={},{}
    local function key(bucket,x,y)
        return bucket..':'..math.floor(x/32)..':'..math.floor(y/32)
    end
    local index={}
    function index.remove(id)
        local k=keys[id]
        if not k then return end
        cells[k][id]=nil;keys[id]=nil
        if not next(cells[k]) then cells[k]=nil end
    end
    function index.put(row)
        index.remove(row.id)
        local k=key(row.bucket,row.x,row.y)
        cells[k]=cells[k] or {};cells[k][row.id]=row;keys[row.id]=k
    end
    function index.closest(bucket,pos,radius,limit)
        local rows,distances={},{}
        for x=math.floor((pos.x-radius)/32),math.floor((pos.x+radius)/32) do
            for y=math.floor((pos.y-radius)/32),math.floor((pos.y+radius)/32) do
                local cell=cells[bucket..':'..x..':'..y]
                if cell then for _,row in pairs(cell) do
                    local d=(row.x-pos.x)^2+(row.y-pos.y)^2+(row.z-pos.z)^2
                    if d<=radius^2 and (#rows<limit or d<=distances[#rows]) then
                        local at=#rows+1
                        while at>1 and (d<distances[at-1] or (d==distances[at-1] and row.id<rows[at-1].id)) do at=at-1 end
                        if at<=limit then
                            table.insert(rows,at,row);table.insert(distances,at,d)
                            if #rows>limit then rows[limit+1]=nil;distances[limit+1]=nil end
                        end
                    end
                end end
            end
        end
        return rows
    end
    return index
end
